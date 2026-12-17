import hashlib
import hmac
import importlib.util
import os
import sys
import types
import unittest
from decimal import Decimal
from pathlib import Path


class _FakeClientError(Exception):
    def __init__(self, error_response, operation_name="PutItem"):
        super().__init__(operation_name)
        self.response = error_response


class _FakeCondition:
    def eq(self, _other):
        return self


class _FakeTable:
    def __init__(self):
        self.sessions = {}
        self.nonces = set()

    def get_item(self, Key=None, **_kwargs):
        user_id = (Key or {}).get("user_id")
        item = self.sessions.get(user_id)
        return {"Item": dict(item)} if item else {}

    def put_item(self, Item=None, ConditionExpression=None, **_kwargs):
        state_key = (Item or {}).get("state", "")
        if ConditionExpression == "attribute_not_exists(#s)" and state_key in self.nonces:
            raise _FakeClientError({"Error": {"Code": "ConditionalCheckFailedException"}})
        self.nonces.add(state_key)
        return {}


class _FakeDynamoResource:
    def __init__(self, allowed_tables=None):
        self.tables = {}
        self.allowed_tables = set(allowed_tables) if allowed_tables is not None else None
        self.requested_regions = []

    def Table(self, name):
        if self.allowed_tables is not None and name not in self.allowed_tables:
            raise _FakeClientError(
                {"Error": {"Code": "AccessDeniedException", "Message": f"Unauthorized table: {name}"}},
                "Table",
            )
        if name not in self.tables:
            self.tables[name] = _FakeTable()
        return self.tables[name]


def _load_lambda_module(env_overrides=None, allowed_tables=None):
    resource = _FakeDynamoResource(allowed_tables=allowed_tables)

    def _boto3_resource(_service, **kwargs):
        resource.requested_regions.append(kwargs.get("region_name"))
        return resource

    boto3_mod = types.ModuleType("boto3")
    boto3_mod.resource = _boto3_resource
    boto3_mod.client = lambda *_args, **_kwargs: None

    boto3_dyn = types.ModuleType("boto3.dynamodb")
    boto3_cond = types.ModuleType("boto3.dynamodb.conditions")
    boto3_cond.Key = lambda _name: _FakeCondition()
    boto3_cond.Attr = lambda _name: _FakeCondition()

    botocore_mod = types.ModuleType("botocore")
    botocore_exc = types.ModuleType("botocore.exceptions")
    botocore_exc.ClientError = _FakeClientError

    redis_mod = types.ModuleType("redis")
    redis_mod.Redis = lambda *_args, **_kwargs: None

    stubs = {
        "boto3": boto3_mod,
        "boto3.dynamodb": boto3_dyn,
        "boto3.dynamodb.conditions": boto3_cond,
        "botocore": botocore_mod,
        "botocore.exceptions": botocore_exc,
        "redis": redis_mod,
    }
    previous = {name: sys.modules.get(name) for name in stubs}
    sys.modules.update(stubs)

    previous_env = {
        key: os.environ.get(key)
        for key in (
            "HMAC_SECRET_KEY",
            "SESSION_SECRET",
            "REDIS_HOST",
            "DYNAMODB_TABLE",
            "STRAVA_AUTH_TABLE",
            "AWS_REGION",
        )
    }
    os.environ["HMAC_SECRET_KEY"] = "test-hmac-secret-at-least-32-chars!"
    os.environ["SESSION_SECRET"] = "test-session-secret-at-least-32-ch!"
    os.environ.pop("REDIS_HOST", None)
    for key, val in (env_overrides or {}).items():
        if val is None:
            os.environ.pop(key, None)
        else:
            os.environ[key] = val

    module_path = Path(__file__).resolve().with_name("lambda_function.py")
    spec = importlib.util.spec_from_file_location("runcyra_lambda_test_mod", module_path)
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    try:
        spec.loader.exec_module(module)
        module._test_resource = resource
    finally:
        for name, orig in previous.items():
            if orig is None:
                sys.modules.pop(name, None)
            else:
                sys.modules[name] = orig
        for key, orig in previous_env.items():
            if orig is None:
                os.environ.pop(key, None)
            else:
                os.environ[key] = orig
    return module


class LambdaFunctionSecurityTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.mod = _load_lambda_module()

    def setUp(self):
        self.mod.table.sessions.clear()
        self.mod.strava_table.nonces.clear()

    def test_decimal_encoder_serializes_int_and_float(self):
        encoded = self.mod.DecimalEncoder().encode(
            {"whole": Decimal("42"), "fraction": Decimal("3.25")}
        )
        self.assertEqual(encoded, '{"whole": 42, "fraction": 3.25}')

    def test_verify_hmac_valid_and_rejects_replay_nonce(self):
        import time

        user_id = "athlete-123"
        session_nonce = "sess-nonce-xyz"
        self.mod.table.sessions[user_id] = {
            "session_nonce": session_nonce,
            "session_expires_at": int(time.time()) + 3600,
        }
        derived_key = hmac.new(
            self.mod.SESSION_SECRET,
            f"{user_id}:{session_nonce}".encode("utf-8"),
            hashlib.sha256,
        ).hexdigest().encode("utf-8")

        ts = str(int(time.time()))
        req_nonce = "nonce-unique-0001"
        body = '{"user_id": "athlete-123", "xp": 50}'
        canonical = f"POST:/sync:{body}:{ts}:{req_nonce}"
        sig = hmac.new(derived_key, canonical.encode("utf-8"), hashlib.sha256).hexdigest()

        event = {
            "httpMethod": "POST",
            "headers": {"X-Signature": sig, "X-Timestamp": ts, "X-Nonce": req_nonce},
            "body": body,
        }
        self.assertTrue(self.mod.verify_hmac(event, "/sync"))
        self.assertFalse(self.mod.verify_hmac(event, "/sync"))

        tampered = {
            **event,
            "body": '{"user_id": "athlete-123", "xp": 9999}',
            "headers": {**event["headers"], "X-Nonce": "nonce-unique-0002"},
        }
        self.assertFalse(self.mod.verify_hmac(tampered, "/sync"))

    def test_verify_hmac_query_valid_and_rejects_wrong_method(self):
        import time

        user_id = "athlete-q1"
        session_nonce = "sess-q-nonce"
        self.mod.table.sessions[user_id] = {
            "session_nonce": session_nonce,
            "session_expires_at": int(time.time()) + 3600,
        }
        derived_key = hmac.new(
            self.mod.SESSION_SECRET,
            f"{user_id}:{session_nonce}".encode("utf-8"),
            hashlib.sha256,
        ).hexdigest().encode("utf-8")

        ts = str(int(time.time()))
        req_nonce = "query-nonce-0001"
        canonical = f"GET:/leaderboard?user_id={user_id}&timestamp={ts}&nonce={req_nonce}"
        sig = hmac.new(derived_key, canonical.encode("utf-8"), hashlib.sha256).hexdigest()

        get_event = {
            "httpMethod": "GET",
            "headers": {"X-Signature": sig, "X-Timestamp": ts, "X-Nonce": req_nonce},
            "queryStringParameters": {"user_id": user_id, "timestamp": ts, "nonce": req_nonce},
        }
        self.assertTrue(self.mod.verify_hmac_query(get_event, "/leaderboard"))

        post_event = {**get_event, "httpMethod": "POST"}
        self.assertFalse(self.mod.verify_hmac_query(post_event, "/leaderboard"))

    def test_respond_html_sets_security_headers(self):
        res = self.mod.respond_html(200, "<html><body>OK</body></html>")
        self.assertEqual(res["statusCode"], 200)
        self.assertEqual(res["headers"]["X-Content-Type-Options"], "nosniff")
        self.assertEqual(res["headers"]["X-Frame-Options"], "DENY")
        self.assertIn("frame-ancestors 'none'", res["headers"]["Content-Security-Policy"])

    def test_strava_state_round_trip_and_tamper_rejection(self):
        state, _exp = self.mod._sign_strava_state("athlete-s1", ttl_seconds=120)
        self.assertIsNotNone(state)
        self.assertEqual(self.mod._verify_strava_state(state), "athlete-s1")
        tampered = f"{state[:-4]}0000" if not state.endswith("0000") else f"{state[:-4]}1111"
        self.assertIsNone(self.mod._verify_strava_state(tampered))

    def test_dynamodb_table_and_region_wired_from_env(self):
        mod = _load_lambda_module(
            env_overrides={
                "DYNAMODB_TABLE": "runcyra_staging_athlete_profiles",
                "STRAVA_AUTH_TABLE": "runcyra_staging_strava_auth_codes",
                "AWS_REGION": "eu-central-1",
            },
            allowed_tables={
                "runcyra_staging_athlete_profiles",
                "runcyra_staging_strava_auth_codes",
            },
        )
        self.assertEqual(mod.TABLE_NAME, "runcyra_staging_athlete_profiles")
        self.assertEqual(mod.STRAVA_AUTH_TABLE, "runcyra_staging_strava_auth_codes")
        self.assertEqual(mod._test_resource.requested_regions, ["eu-central-1"])

    def test_deploy_lambda_directly_uses_environment_scoped_name(self):
        deploy_path = Path(__file__).resolve().parents[1] / "deploy_lambda_directly.py"
        spec = importlib.util.spec_from_file_location("runcyra_deploy_lambda_test", deploy_path)
        assert spec is not None and spec.loader is not None
        deploy_mod = importlib.util.module_from_spec(spec)
        boto3_mod = types.ModuleType("boto3")
        boto3_mod.client = lambda *_args, **_kwargs: None
        prev_boto3 = sys.modules.get("boto3")
        sys.modules["boto3"] = boto3_mod
        try:
            spec.loader.exec_module(deploy_mod)
        finally:
            if prev_boto3 is None:
                sys.modules.pop("boto3", None)
            else:
                sys.modules["boto3"] = prev_boto3

        staging_cfg = deploy_mod.resolve_deploy_config(environment="staging", region="eu-central-1")
        self.assertEqual(staging_cfg["function_name"], "runcyra-staging-serverless-api")
        self.assertEqual(staging_cfg["region"], "eu-central-1")

        prod_cfg = deploy_mod.resolve_deploy_config(environment="production")
        self.assertEqual(prod_cfg["function_name"], "runcyra-production-serverless-api")


if __name__ == "__main__":
    unittest.main()
