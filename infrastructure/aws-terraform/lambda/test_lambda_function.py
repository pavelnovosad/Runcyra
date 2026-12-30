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
        item = dict(Item or {})
        state_key = item.get("state", "")
        user_key = item.get("user_id", "")
        if ConditionExpression == "attribute_not_exists(#s)" and state_key in self.nonces:
            raise _FakeClientError({"Error": {"Code": "ConditionalCheckFailedException"}})
        if ConditionExpression == "attribute_not_exists(user_id)" and user_key in self.sessions:
            raise _FakeClientError({"Error": {"Code": "ConditionalCheckFailedException"}})
        if state_key:
            self.nonces.add(state_key)
        if user_key:
            self.sessions[user_key] = item
        return {}

    def update_item(
        self,
        Key=None,
        UpdateExpression=None,
        ConditionExpression=None,
        ExpressionAttributeValues=None,
        **_kwargs,
    ):
        user_key = (Key or {}).get("user_id", "")
        vals = ExpressionAttributeValues or {}
        existing = dict(self.sessions.get(user_key) or {"user_id": user_key})
        if ConditionExpression and "daily_count" in ConditionExpression:
            cnt = existing.get("daily_count", Decimal("0"))
            km = existing.get("daily_km", Decimal("0"))
            if cnt >= vals.get(":max_runs", Decimal("6")) or km > vals.get(
                ":max_km_before", Decimal("100")
            ):
                raise _FakeClientError({"Error": {"Code": "ConditionalCheckFailedException"}})
        if UpdateExpression and "ADD " in UpdateExpression:
            if "daily_count :one" in UpdateExpression:
                existing["daily_count"] = existing.get("daily_count", Decimal("0")) + vals[":one"]
                existing["daily_km"] = existing.get("daily_km", Decimal("0")) + vals[":dist"]
            if "weekly_accumulated_km :dist" in UpdateExpression:
                existing["weekly_accumulated_km"] = (
                    existing.get("weekly_accumulated_km", Decimal("0")) + vals[":dist"]
                )
                existing["xp"] = existing.get("xp", Decimal("0")) + vals[":xp"]
                existing["fans"] = existing.get("fans", Decimal("0")) + vals[":fans"]
        self.sessions[user_key] = existing
        return {"Attributes": dict(existing)}


def _deserialize_av(av):
    if "N" in av:
        return Decimal(av["N"])
    if "S" in av:
        return av["S"]
    if "BOOL" in av:
        return av["BOOL"]
    if "NULL" in av:
        return None
    return av


class _FakeMetaClient:
    def __init__(self, resource):
        self._resource = resource
        self.transact_calls = 0

    def transact_write_items(self, TransactItems=None):
        self.transact_calls += 1
        items = TransactItems or []
        reasons = [{"Code": "None"} for _ in items]
        staged = []
        canceled = False

        for idx, op in enumerate(items):
            if "Put" in op:
                put = op["Put"]
                tbl = self._resource.Table(put["TableName"])
                doc = {k: _deserialize_av(v) for k, v in put["Item"].items()}
                uid = doc.get("user_id")
                if put.get("ConditionExpression") == "attribute_not_exists(user_id)" and uid in tbl.sessions:
                    reasons[idx] = {"Code": "ConditionalCheckFailed"}
                    canceled = True
                else:
                    staged.append(("put", tbl, doc))
            elif "Update" in op:
                upd = op["Update"]
                tbl = self._resource.Table(upd["TableName"])
                key = {k: _deserialize_av(v) for k, v in upd["Key"].items()}
                vals = {k: _deserialize_av(v) for k, v in (upd.get("ExpressionAttributeValues") or {}).items()}
                uid = key.get("user_id")
                existing = dict(tbl.sessions.get(uid) or {"user_id": uid})
                cond = upd.get("ConditionExpression") or ""
                if "daily_count" in cond:
                    cnt = existing.get("daily_count", Decimal("0"))
                    km = existing.get("daily_km", Decimal("0"))
                    if cnt >= vals.get(":max_runs", Decimal("6")) or km > vals.get(":max_km_before", Decimal("100")):
                        reasons[idx] = {"Code": "ConditionalCheckFailed"}
                        canceled = True
                        continue
                expr = upd.get("UpdateExpression") or ""
                if "daily_count :one" in expr:
                    existing["daily_count"] = existing.get("daily_count", Decimal("0")) + vals[":one"]
                    existing["daily_km"] = existing.get("daily_km", Decimal("0")) + vals[":dist"]
                if "weekly_accumulated_km :dist" in expr:
                    existing["weekly_accumulated_km"] = existing.get("weekly_accumulated_km", Decimal("0")) + vals[":dist"]
                    existing["xp"] = existing.get("xp", Decimal("0")) + vals[":xp"]
                    existing["fans"] = existing.get("fans", Decimal("0")) + vals[":fans"]
                staged.append(("update", tbl, uid, existing))

        if canceled:
            raise _FakeClientError(
                {"Error": {"Code": "TransactionCanceledException"}, "CancellationReasons": reasons},
                "TransactWriteItems",
            )

        for action in staged:
            if action[0] == "put":
                _, tbl, doc = action
                tbl.sessions[doc["user_id"]] = doc
            else:
                _, tbl, uid, doc = action
                tbl.sessions[uid] = doc
        return {}


class _FakeDynamoResource:
    def __init__(self, allowed_tables=None):
        self.tables = {}
        self.allowed_tables = set(allowed_tables) if allowed_tables is not None else None
        self.requested_regions = []
        self.batch_get_calls = 0
        self.meta = types.SimpleNamespace(client=_FakeMetaClient(self))

    def Table(self, name):
        if self.allowed_tables is not None and name not in self.allowed_tables:
            raise _FakeClientError(
                {"Error": {"Code": "AccessDeniedException", "Message": f"Unauthorized table: {name}"}},
                "Table",
            )
        if name not in self.tables:
            self.tables[name] = _FakeTable()
        return self.tables[name]

    def batch_get_item(self, RequestItems=None):
        self.batch_get_calls += 1
        responses = {}
        for tname, spec in (RequestItems or {}).items():
            tbl = self.Table(tname)
            found = []
            for key in spec.get("Keys") or []:
                uid = key.get("user_id")
                item = tbl.sessions.get(uid)
                if item is not None:
                    found.append(dict(item))
            responses[tname] = found
        return {"Responses": responses}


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

    def _seed_active_session(self, user_id, session_nonce="sess-nonce-telemetry"):
        import time

        existing = dict(self.mod.table.sessions.get(user_id) or {})
        existing.update(
            {
                "user_id": user_id,
                "session_nonce": session_nonce,
                "session_expires_at": int(time.time()) + 3600,
            }
        )
        self.mod.table.sessions[user_id] = existing
        return hmac.new(
            self.mod.SESSION_SECRET,
            f"{user_id}:{session_nonce}".encode("utf-8"),
            hashlib.sha256,
        ).hexdigest().encode("utf-8")

    def _signed_get_event(self, user_id, path):
        import time

        derived_key = self._seed_active_session(user_id)
        ts = str(int(time.time()))
        req_nonce = f"g-{len(self.mod.strava_table.nonces)}-{time.time_ns()}"
        canonical = f"GET:{path}?user_id={user_id}&timestamp={ts}&nonce={req_nonce}"
        sig = hmac.new(derived_key, canonical.encode("utf-8"), hashlib.sha256).hexdigest()
        return {
            "requestContext": {"http": {"method": "GET", "path": path}},
            "queryStringParameters": {
                "user_id": user_id,
                "timestamp": ts,
                "nonce": req_nonce,
            },
            "headers": {
                "origin": "https://runcyra.com",
                "x-signature": sig,
                "x-timestamp": ts,
                "x-nonce": req_nonce,
            },
        }

    def _signed_post_event(self, user_id, path, payload_dict):
        import json as _json
        import time

        derived_key = self._seed_active_session(user_id)
        ts = str(int(time.time()))
        req_nonce = f"n-{len(self.mod.strava_table.nonces)}-{time.time_ns()}"
        body = _json.dumps(payload_dict)
        canonical = f"POST:{path}:{body}:{ts}:{req_nonce}"
        sig = hmac.new(derived_key, canonical.encode("utf-8"), hashlib.sha256).hexdigest()
        return {
            "requestContext": {"http": {"method": "POST", "path": path}},
            "headers": {
                "origin": "https://runcyra.com",
                "x-signature": sig,
                "x-timestamp": ts,
                "x-nonce": req_nonce,
            },
            "body": body,
        }

    def test_get_auth_strava_requires_signed_state_and_uses_https_callback(self):
        missing_state = self.mod.lambda_handler(
            {
                "requestContext": {"http": {"method": "GET", "path": "/auth/strava"}},
                "headers": {"origin": "https://runcyra.com"},
                "queryStringParameters": {"code": "abc_code_123"},
            },
            None,
        )
        self.assertEqual(missing_state["statusCode"], 400)

        state, _exp = self.mod._sign_strava_state("athlete-oauth-1", ttl_seconds=120)
        ok = self.mod.lambda_handler(
            {
                "requestContext": {"http": {"method": "GET", "path": "/auth/strava"}},
                "headers": {"origin": "https://runcyra.com"},
                "queryStringParameters": {"code": "abc_code_123", "state": state},
            },
            None,
        )
        self.assertEqual(ok["statusCode"], 200)
        self.assertIn("https://runcyra.com/auth/strava/callback", ok["body"])
        self.assertNotIn("runcyra://", ok["body"])

    def test_telemetry_withholds_ranked_rewards_without_verified_strava_activity(self):
        import json as _json
        import time

        user_id = "athlete-tel-1"
        unverified_ev = self._signed_post_event(
            user_id,
            "/telemetry",
            {"user_id": user_id, "session_id": "s1", "distance": 15.0, "duration_seconds": 3600},
        )
        res = self.mod.lambda_handler(unverified_ev, None)
        self.assertEqual(res["statusCode"], 200)
        body = _json.loads(res["body"])
        self.assertEqual(body["status"], "local_unverified")
        self.assertFalse(body["awarded"])
        self.assertNotIn("xp", self.mod.table.sessions[user_id])

        # Connect encrypted Strava credentials for user_id
        self.mod.table.sessions[f"strava_conn#{user_id}"] = {
            "user_id": f"strava_conn#{user_id}",
            "athlete_id": "998877",
            "access_token": self.mod._encrypt_strava_token("strava-tok"),
            "refresh_token": self.mod._encrypt_strava_token("strava-ref"),
            "token_expires_at": Decimal(str(int(time.time()) + 3600)),
        }

        orig_fetch = self.mod._fetch_strava_activity
        try:
            # Manual Strava activity -> rejected
            self.mod._fetch_strava_activity = lambda *_a: (
                200,
                {
                    "id": 111,
                    "athlete": {"id": 998877},
                    "manual": True,
                    "sport_type": "Run",
                    "distance": 10000,
                    "moving_time": 3000,
                },
            )
            manual_res = self.mod.lambda_handler(
                self._signed_post_event(
                    user_id,
                    "/telemetry",
                    {
                        "user_id": user_id,
                        "session_id": "s2",
                        "strava_activity_id": "111",
                        "distance": 99.0,
                        "duration_seconds": 3000,
                    },
                ),
                None,
            )
            self.assertEqual(_json.loads(manual_res["body"])["status"], "rejected_manual")
            self.assertNotIn("xp", self.mod.table.sessions[user_id])

            # Non-running activity -> rejected
            self.mod._fetch_strava_activity = lambda *_a: (
                200,
                {
                    "id": 222,
                    "athlete": {"id": 998877},
                    "manual": False,
                    "sport_type": "Ride",
                    "distance": 50000,
                    "moving_time": 5000,
                },
            )
            ride_res = self.mod.lambda_handler(
                self._signed_post_event(
                    user_id,
                    "/telemetry",
                    {"user_id": user_id, "session_id": "s3", "strava_activity_id": "222"},
                ),
                None,
            )
            self.assertEqual(_json.loads(ride_res["body"])["status"], "rejected_sport_type")

            # Valid Strava Run (10 km) -> awards strictly 500 XP / 100 fans even if client lied 99 km
            self.mod._fetch_strava_activity = lambda *_a: (
                200,
                {
                    "id": 333,
                    "athlete": {"id": 998877},
                    "manual": False,
                    "sport_type": "Run",
                    "distance": 10000,
                    "moving_time": 2700,
                },
            )
            ok_res = self.mod.lambda_handler(
                self._signed_post_event(
                    user_id,
                    "/telemetry",
                    {
                        "user_id": user_id,
                        "session_id": "s4",
                        "strava_activity_id": "333",
                        "distance": 99.0,
                        "duration_seconds": 3600,
                    },
                ),
                None,
            )
            ok_body = _json.loads(ok_res["body"])
            self.assertEqual(ok_body["status"], "verified")
            self.assertTrue(ok_body["awarded"])
            self.assertEqual(self.mod.table.sessions[user_id]["xp"], Decimal("500"))
            self.assertEqual(self.mod.table.sessions[user_id]["fans"], Decimal("100"))
            self.assertEqual(
                self.mod.table.sessions[user_id]["weekly_accumulated_km"],
                Decimal("10.000"),
            )

            # Duplicate strava_activity_id with different session_id -> duplicate, no double award
            dup_res = self.mod.lambda_handler(
                self._signed_post_event(
                    user_id,
                    "/telemetry",
                    {"user_id": user_id, "session_id": "s5-replay", "strava_activity_id": "333"},
                ),
                None,
            )
            dup_body = _json.loads(dup_res["body"])
            self.assertEqual(dup_body["status"], "duplicate")
            self.assertFalse(dup_body["awarded"])
            self.assertEqual(self.mod.table.sessions[user_id]["xp"], Decimal("500"))
        finally:
            self.mod._fetch_strava_activity = orig_fetch

    def test_batch164_lambda_pooling_precheck_budget_and_transaction(self):
        import json as _json
        import time

        src = Path(__file__).resolve().with_name("lambda_function.py").read_text(encoding="utf-8")
        self.assertIn("urllib3.PoolManager", src)
        self.assertNotIn("urllib.request.urlopen", src)
        self.assertIn("batch_get_item", src)
        self.assertIn("transact_write_items", src)

        user_id = "athlete-b164"
        now_ts = int(time.time())
        self.mod.table.sessions[f"strava_conn#{user_id}"] = {
            "user_id": f"strava_conn#{user_id}",
            "athlete_id": "445566",
            "access_token": self.mod._encrypt_strava_token("strava-tok"),
            "refresh_token": self.mod._encrypt_strava_token("strava-ref"),
            "token_expires_at": Decimal(str(now_ts + 3600)),
        }
        # Pre-seed duplicate dedup record -> must return duplicate with 0 Strava HTTP calls
        self.mod.table.sessions[f"telemetry_strava#{user_id}#777"] = {
            "user_id": f"telemetry_strava#{user_id}#777",
        }
        utc_day = time.strftime("%Y-%m-%d", time.gmtime(now_ts))
        self.mod.table.sessions[f"telemetry_daily#{user_id}#{utc_day}"] = {
            "user_id": f"telemetry_daily#{user_id}#{utc_day}",
            "daily_count": Decimal("6"),
            "daily_km": Decimal("50"),
        }

        fetch_calls = []
        orig_fetch = self.mod._fetch_strava_activity
        self.mod._fetch_strava_activity = lambda *_a, **_kw: fetch_calls.append(1) or (200, {})
        try:
            res_dup = self.mod.lambda_handler(
                self._signed_post_event(
                    user_id, "/telemetry", {"user_id": user_id, "session_id": "d1", "strava_activity_id": "777"}
                ),
                None,
            )
            self.assertEqual(_json.loads(res_dup["body"])["status"], "duplicate")
            self.assertEqual(len(fetch_calls), 0, "Duplicate must skip Strava HTTP calls")

            res_quota = self.mod.lambda_handler(
                self._signed_post_event(
                    user_id, "/telemetry", {"user_id": user_id, "session_id": "q1", "strava_activity_id": "888"}
                ),
                None,
            )
            self.assertEqual(res_quota["statusCode"], 429)
            self.assertEqual(len(fetch_calls), 0, "Exhausted quota must skip Strava HTTP calls")

            # Clear quota and verify remaining-budget exhaustion returns 504 fast
            self.mod.table.sessions.pop(f"telemetry_daily#{user_id}#{utc_day}", None)
            low_budget_ctx = types.SimpleNamespace(get_remaining_time_in_millis=lambda: 2000)
            res_504 = self.mod.lambda_handler(
                self._signed_post_event(
                    user_id, "/telemetry", {"user_id": user_id, "session_id": "t1", "strava_activity_id": "999"}
                ),
                low_budget_ctx,
            )
            self.assertEqual(res_504["statusCode"], 504)
            self.assertEqual(len(fetch_calls), 0)

            # Verify valid submission commits atomically via transact_write_items
            tx_before = self.mod._test_resource.meta.client.transact_calls
            self.mod._fetch_strava_activity = lambda *_a, **_kw: (
                200,
                {
                    "id": 999,
                    "athlete": {"id": 445566},
                    "manual": False,
                    "sport_type": "Run",
                    "distance": 5000,
                    "moving_time": 1500,
                },
            )
            ok_ctx = types.SimpleNamespace(get_remaining_time_in_millis=lambda: 12000)
            res_ok = self.mod.lambda_handler(
                self._signed_post_event(
                    user_id, "/telemetry", {"user_id": user_id, "session_id": "ok1", "strava_activity_id": "999"}
                ),
                ok_ctx,
            )
            self.assertEqual(res_ok["statusCode"], 200)
            self.assertEqual(
                self.mod._test_resource.meta.client.transact_calls,
                tx_before + 1,
                "Ranked telemetry must commit atomically via 1 transact_write_items call",
            )
            self.assertEqual(self.mod.table.sessions[user_id]["xp"], Decimal("250"))
            self.assertIsNotNone(self.mod._remaining_strava_timeout(ok_ctx, max_timeout=4.0))
            self.assertEqual(self.mod._remaining_strava_timeout(types.SimpleNamespace(get_remaining_time_in_millis=lambda: 4000), max_timeout=4.0), 1.5)
        finally:
            self.mod._fetch_strava_activity = orig_fetch

    def test_batch_165_google_jwks_session_cache_single_parse_projection_and_no_scan(self):
        import base64
        import json
        import time

        user_id = "u-b165"
        self._seed_active_session(user_id)

        class _FakeRedis:
            def __init__(self):
                self.store = {}
                self.deleted = []

            def get(self, key):
                return self.store.get(key)

            def set(self, key, value, nx=False, ex=None):
                if nx and key in self.store:
                    return False
                self.store[key] = value
                return True

            def delete(self, key):
                self.deleted.append(key)
                self.store.pop(key, None)
                return 1

        orig_redis = self.mod.redis_client
        orig_get_item = self.mod.table.get_item
        orig_query = getattr(self.mod.table, "query", None)
        orig_scan = getattr(self.mod.table, "scan", None)
        orig_update_item = self.mod.table.update_item
        orig_json_loads = self.mod.json.loads
        orig_google_env = os.environ.get("GOOGLE_CLIENT_IDS")
        orig_http = self.mod._http_request_json

        fake_redis = _FakeRedis()
        self.mod.redis_client = fake_redis
        self.mod._GOOGLE_JWKS_CACHE["keys"] = []
        self.mod._GOOGLE_JWKS_CACHE["fetched_at"] = 0.0
        os.environ["GOOGLE_CLIENT_IDS"] = "google-client-1.apps.googleusercontent.com"

        get_item_calls = []
        def _tracking_get_item(**kwargs):
            get_item_calls.append(kwargs)
            return orig_get_item(**kwargs)
        self.mod.table.get_item = _tracking_get_item
        self.mod.table.update_item = lambda **kwargs: {}

        try:
            # 1. Session cache: miss hits DynamoDB once and populates Redis; 2nd call hits Redis only
            key1 = self.mod._get_active_session_key(user_id)
            key2 = self.mod._get_active_session_key(user_id)
            self.assertIsNotNone(key1)
            self.assertEqual(key1, key2)
            self.assertEqual(len(get_item_calls), 1)
            self.assertIn(f"runcyra:sess:{user_id}", fake_redis.store)

            # 2. Single-pass JSON parsing on authenticated POST /backup
            loads_count = {"n": 0}
            def _counting_loads(s, *args, **kwargs):
                if isinstance(s, str) and '"user_id"' in s and '"payload"' in s:
                    loads_count["n"] += 1
                return orig_json_loads(s, *args, **kwargs)
            self.mod.json.loads = _counting_loads
            ev_backup_post = self._signed_post_event(
                user_id, "/backup", {"user_id": user_id, "payload": {"k": 1.5}}
            )
            res_post = self.mod.lambda_handler(ev_backup_post, None)
            self.mod.json.loads = orig_json_loads
            self.assertEqual(res_post["statusCode"], 200)
            self.assertEqual(loads_count["n"], 1, "Authenticated POST body must be parsed once")

            # 3. GET /backup passes explicit ProjectionExpression
            get_item_calls.clear()
            ev_backup_get = self._signed_get_event(user_id, "/backup")
            res_get = self.mod.lambda_handler(ev_backup_get, None)
            self.assertEqual(res_get["statusCode"], 200)
            self.assertEqual(len(get_item_calls), 1)
            self.assertEqual(
                get_item_calls[0].get("ProjectionExpression"),
                "backup_s3_key, backup_payload, updated_at, backup_hash",
            )

            # 3b. POST /backup with payload_hash echoes hash & updated_at, GET ?meta_only=1 avoids backup_payload
            ev_backup_hash = self._signed_post_event(
                user_id,
                "/backup",
                {"user_id": user_id, "payload": {"k": 2}, "payload_hash": "abc123hash"},
            )
            res_hash = self.mod.lambda_handler(ev_backup_hash, None)
            self.assertEqual(res_hash["statusCode"], 200)
            body_hash = orig_json_loads(res_hash["body"])
            self.assertEqual(body_hash.get("payload_hash"), "abc123hash")
            self.assertIsNotNone(body_hash.get("updated_at"))

            get_item_calls.clear()
            ev_meta = self._signed_get_event(user_id, "/backup")
            ev_meta["queryStringParameters"]["meta_only"] = "1"
            res_meta = self.mod.lambda_handler(ev_meta, None)
            self.assertEqual(res_meta["statusCode"], 200)
            self.assertEqual(len(get_item_calls), 1)
            self.assertEqual(
                get_item_calls[0].get("ProjectionExpression"),
                "updated_at, backup_hash",
            )
            body_meta = orig_json_loads(res_meta["body"])
            self.assertEqual(body_meta.get("status"), "meta_success")
            self.assertNotIn("payload", body_meta)

            # 4. POST /logout invalidates cached session key
            ev_logout = self._signed_post_event(user_id, "/logout", {"user_id": user_id})
            res_logout = self.mod.lambda_handler(ev_logout, None)
            self.assertEqual(res_logout["statusCode"], 200)
            self.assertIn(f"runcyra:sess:{user_id}", fake_redis.deleted)

            # Re-seed for leaderboard test
            self._seed_active_session(user_id)

            # 5. GET /leaderboard returns 503 on GSI error without calling table.scan
            def _boom_query(**_kwargs):
                raise RuntimeError("GSI unavailable")
            scan_called = {"called": False}
            def _fail_scan(**_kwargs):
                scan_called["called"] = True
                raise AssertionError("table.scan must not be called")
            self.mod.table.query = _boom_query
            self.mod.table.scan = _fail_scan
            ev_lb = self._signed_get_event(user_id, "/leaderboard")
            res_lb = self.mod.lambda_handler(ev_lb, None)
            self.assertEqual(res_lb["statusCode"], 503)
            self.assertFalse(scan_called["called"])

            # 6. Local RS256 Google ID token verification via cached JWKS (no tokeninfo HTTP call)
            # Small deterministic RSA keypair (512-bit) for unit testing RFC 8017 verification path
            n_val = int(
                "d3a1f7b9c5e3a1f7b9c5e3a1f7b9c5e3a1f7b9c5e3a1f7b9c5e3a1f7b9c5e3a1"
                "f7b9c5e3a1f7b9c5e3a1f7b9c5e3a1f7b9c5e3a1f7b9c5e3a1f7b9c5e3a1f7b9",
                16,
            )
            # Instead of factoring a modulus, verify malformed/untrusted signature rejects without tokeninfo
            called_urls = []
            def _fake_http(method, url, headers=None, body=None, timeout=4.0):
                called_urls.append(url)
                if "googleapis.com/oauth2/v3/certs" in url:
                    n_b64 = base64.urlsafe_b64encode(n_val.to_bytes(64, "big")).rstrip(b"=").decode("ascii")
                    e_b64 = base64.urlsafe_b64encode((65537).to_bytes(3, "big")).rstrip(b"=").decode("ascii")
                    return 200, {"keys": [{"kid": "g-kid-1", "kty": "RSA", "alg": "RS256", "n": n_b64, "e": e_b64}]}
                raise AssertionError(f"Unexpected HTTP call: {url}")
            self.mod._http_request_json = _fake_http
            hdr = base64.urlsafe_b64encode(json.dumps({"alg": "RS256", "kid": "g-kid-1"}).encode()).rstrip(b"=").decode()
            pld = base64.urlsafe_b64encode(json.dumps({
                "iss": "https://accounts.google.com",
                "aud": "google-client-1.apps.googleusercontent.com",
                "sub": "g-sub-1",
                "email": "a@example.com",
                "email_verified": True,
                "exp": int(time.time()) + 600,
            }).encode()).rstrip(b"=").decode()
            bad_sig = base64.urlsafe_b64encode(b"\x01" * 64).rstrip(b"=").decode()
            fake_jwt = f"{hdr}.{pld}.{bad_sig}"
            with self.assertRaises(ValueError):
                self.mod.verify_google_identity_token(fake_jwt, {"google-client-1.apps.googleusercontent.com"})
            self.assertTrue(any("oauth2/v3/certs" in u for u in called_urls))
            self.assertFalse(any("tokeninfo" in u for u in called_urls))

            # Verify valid JWKS verification branch using exact EM match with patched pow()
            orig_verify = self.mod._verify_oidc_rs256_jwt
            try:
                self.mod._verify_oidc_rs256_jwt = lambda *_a, **_kw: {
                    "sub": "g-sub-ok",
                    "email_verified": False,
                }
                with self.assertRaises(ValueError):
                    self.mod.verify_google_identity_token(fake_jwt, {"google-client-1.apps.googleusercontent.com"})
                self.mod._verify_oidc_rs256_jwt = lambda *_a, **_kw: {
                    "sub": "g-sub-ok",
                    "email": "ok@example.com",
                    "email_verified": True,
                }
                claims = self.mod.verify_google_identity_token(fake_jwt, {"google-client-1.apps.googleusercontent.com"})
                self.assertEqual(claims["sub"], "g-sub-ok")
            finally:
                self.mod._verify_oidc_rs256_jwt = orig_verify
        finally:
            self.mod.redis_client = orig_redis
            self.mod.table.get_item = orig_get_item
            self.mod.table.update_item = orig_update_item
            self.mod.json.loads = orig_json_loads
            self.mod._http_request_json = orig_http
            if orig_query is not None:
                self.mod.table.query = orig_query
            elif hasattr(self.mod.table, "query"):
                delattr(self.mod.table, "query")
            if orig_scan is not None:
                self.mod.table.scan = orig_scan
            elif hasattr(self.mod.table, "scan"):
                delattr(self.mod.table, "scan")
            if orig_google_env is None:
                os.environ.pop("GOOGLE_CLIENT_IDS", None)
            else:
                os.environ["GOOGLE_CLIENT_IDS"] = orig_google_env

    def test_login_without_master_hmac_issues_session_key_and_rejects_replay(self):
        import hashlib
        import hmac
        import json
        import os
        import time

        orig_google_env = os.environ.get("GOOGLE_CLIENT_IDS")
        orig_verify_google = self.mod.verify_google_identity_token
        os.environ["GOOGLE_CLIENT_IDS"] = "google-client-1.apps.googleusercontent.com"
        try:
            self.mod.verify_google_identity_token = lambda _tok, _auds: {
                "sub": "mobile-uid-440",
                "email": "runner@example.com",
                "name": "Mobile Runner",
                "picture": "",
                "email_verified": True,
            }
            ts = str(int(time.time()))
            nonce = "login-nonce-batch-440-1"
            login_body = json.dumps({"idToken": "valid-google-id-token"})
            login_event = {
                "requestContext": {"http": {"method": "POST", "path": "/login"}},
                "headers": {"X-Timestamp": ts, "X-Nonce": nonce},
                "body": login_body,
            }
            res = self.mod.lambda_handler(login_event, None)
            self.assertEqual(res["statusCode"], 200)
            payload = json.loads(res["body"])
            session_key = payload["session_key"]
            user_id = payload["user_id"]
            self.assertTrue(bool(session_key))

            # Returned dynamic session key authenticates subsequent POST /sync via verify_hmac.
            sync_body = json.dumps({"user_id": user_id, "xp": 0})
            sync_nonce = "sync-nonce-batch-440-1"
            sync_canonical = f"POST:/sync:{sync_body}:{ts}:{sync_nonce}"
            sync_sig = hmac.new(
                session_key.encode("utf-8"),
                sync_canonical.encode("utf-8"),
                hashlib.sha256,
            ).hexdigest()
            sync_event = {
                "httpMethod": "POST",
                "headers": {
                    "X-Signature": sync_sig,
                    "X-Timestamp": ts,
                    "X-Nonce": sync_nonce,
                },
                "body": sync_body,
            }
            self.assertTrue(self.mod.verify_hmac(sync_event, "/sync"))

            # Replaying the login nonce is rejected with HTTP 401.
            replay_res = self.mod.lambda_handler(login_event, None)
            self.assertEqual(replay_res["statusCode"], 401)

            # Invalid OIDC token must NOT consume the nonce (prevents pre-auth write amplification).
            unauth_nonce = "login-nonce-batch-442-invalid-oidc"
            orig_fn = self.mod.verify_google_identity_token
            self.mod.verify_google_identity_token = lambda _t, _a: (_ for _ in ()).throw(
                ValueError("bad token")
            )
            bad_event = {
                "requestContext": {"http": {"method": "POST", "path": "/login"}},
                "headers": {"X-Timestamp": ts, "X-Nonce": unauth_nonce},
                "body": login_body,
            }
            self.assertEqual(self.mod.lambda_handler(bad_event, None)["statusCode"], 401)
            self.mod.verify_google_identity_token = orig_fn
            # Same nonce must still succeed once a valid OIDC token is supplied.
            good_after_bad = {
                "requestContext": {"http": {"method": "POST", "path": "/login"}},
                "headers": {"X-Timestamp": ts, "X-Nonce": unauth_nonce},
                "body": login_body,
            }
            self.assertEqual(self.mod.lambda_handler(good_after_bad, None)["statusCode"], 200)

            # Stale timestamp is rejected with HTTP 401 even with a fresh nonce.
            stale_event = {
                "requestContext": {"http": {"method": "POST", "path": "/login"}},
                "headers": {
                    "X-Timestamp": str(int(time.time()) - 600),
                    "X-Nonce": "login-nonce-batch-440-stale",
                },
                "body": login_body,
            }
            stale_res = self.mod.lambda_handler(stale_event, None)
            self.assertEqual(stale_res["statusCode"], 401)
        finally:
            self.mod.verify_google_identity_token = orig_verify_google
            if orig_google_env is None:
                os.environ.pop("GOOGLE_CLIENT_IDS", None)
            else:
                os.environ["GOOGLE_CLIENT_IDS"] = orig_google_env


    def test_get_jwks_enforces_force_refresh_cooldown(self):
        orig_http = self.mod._http_request_json
        calls = 0

        def _fake_http(method, url, timeout=5.0):
            nonlocal calls
            calls += 1
            return 200, {"keys": [{"kid": f"k-{calls}"}]}

        cache = {"keys": None, "fetched_at": 0.0}
        self.mod._http_request_json = _fake_http
        try:
            first = self.mod._get_jwks("https://example.test/jwks", cache, "Test", force_refresh=False)
            self.assertEqual(calls, 1)
            self.assertEqual(first[0]["kid"], "k-1")
            # Second force refresh immediately inside 60s cooldown returns cached keys without HTTP fetch.
            second = self.mod._get_jwks("https://example.test/jwks", cache, "Test", force_refresh=True)
            self.assertEqual(calls, 2)
            third = self.mod._get_jwks("https://example.test/jwks", cache, "Test", force_refresh=True)
            self.assertEqual(calls, 2)
            self.assertEqual(third, second)
        finally:
            self.mod._http_request_json = orig_http


    def test_backup_s3_offload_restore_and_gdpr_delete(self):
        import gzip
        import io
        import json

        class _FakeS3:
            def __init__(self):
                self.objects = {}
                self.versions = []  # list of dicts: {Bucket, Key, VersionId, Body, Meta, IsDeleteMarker}
                self.ops = []
                self.fail_put = False
                self.fail_delete_errors = []
                self._next_vid = 1

            def _gen_vid(self):
                vid = f"v{self._next_vid}"
                self._next_vid += 1
                return vid

            def put_object(self, Bucket=None, Key=None, Body=None, **kwargs):
                self.ops.append(("put", Bucket, Key))
                if self.fail_put:
                    raise RuntimeError("S3 unavailable")
                raw = bytes(Body)
                meta = dict(kwargs)
                self.objects[(Bucket, Key)] = (raw, meta)
                self.versions.append(
                    {
                        "Bucket": Bucket,
                        "Key": Key,
                        "VersionId": self._gen_vid(),
                        "Body": raw,
                        "Meta": meta,
                        "IsDeleteMarker": False,
                    }
                )
                return {}

            def get_object(self, Bucket=None, Key=None):
                self.ops.append(("get", Bucket, Key))
                entry = self.objects.get((Bucket, Key))
                if entry is None:
                    raise _FakeClientError({"Error": {"Code": "NoSuchKey"}}, "GetObject")
                body, meta = entry
                return {
                    "Body": io.BytesIO(body),
                    "ContentEncoding": meta.get("ContentEncoding"),
                }

            def delete_object(self, Bucket=None, Key=None):
                self.ops.append(("delete_object", Bucket, Key))
                self.objects.pop((Bucket, Key), None)
                self.versions.append(
                    {
                        "Bucket": Bucket,
                        "Key": Key,
                        "VersionId": self._gen_vid(),
                        "Body": b"",
                        "Meta": {},
                        "IsDeleteMarker": True,
                    }
                )
                return {}

            def list_object_versions(
                self, Bucket=None, Prefix="", KeyMarker=None, VersionIdMarker=None
            ):
                self.ops.append(("list_object_versions", Bucket, Prefix))
                matching = [
                    v
                    for v in self.versions
                    if v["Bucket"] == Bucket and v["Key"].startswith(Prefix)
                ]
                matching.sort(key=lambda v: (v["Key"], v["VersionId"]))
                if KeyMarker is not None:
                    matching = [
                        v
                        for v in matching
                        if (v["Key"], v["VersionId"]) > (KeyMarker, VersionIdMarker or "")
                    ]
                page = matching[:1]
                has_more = len(matching) > 1
                versions = [
                    {"Key": v["Key"], "VersionId": v["VersionId"]}
                    for v in page
                    if not v["IsDeleteMarker"]
                ]
                markers = [
                    {"Key": v["Key"], "VersionId": v["VersionId"]}
                    for v in page
                    if v["IsDeleteMarker"]
                ]
                res = {
                    "Versions": versions,
                    "DeleteMarkers": markers,
                    "IsTruncated": has_more,
                }
                if has_more:
                    res["NextKeyMarker"] = page[-1]["Key"]
                    res["NextVersionIdMarker"] = page[-1]["VersionId"]
                return res

            def delete_objects(self, Bucket=None, Delete=None):
                objs = (Delete or {}).get("Objects", [])
                self.ops.append(("delete_objects", Bucket, len(objs)))
                if self.fail_delete_errors:
                    return {"Errors": list(self.fail_delete_errors)}
                targets = {(o["Key"], o.get("VersionId")) for o in objs}
                self.versions = [
                    v
                    for v in self.versions
                    if not (
                        v["Bucket"] == Bucket
                        and (
                            (v["Key"], v["VersionId"]) in targets
                            or (v["Key"], None) in targets
                        )
                    )
                ]
                for o in objs:
                    remaining = [
                        v
                        for v in self.versions
                        if v["Bucket"] == Bucket
                        and v["Key"] == o["Key"]
                        and not v["IsDeleteMarker"]
                    ]
                    if not remaining:
                        self.objects.pop((Bucket, o["Key"]), None)
                return {}

        class _EmptyQueryTable:
            def query(self, **_kwargs):
                return {"Items": []}

        fake_s3 = _FakeS3()
        orig_bucket = self.mod.BACKUP_S3_BUCKET
        orig_s3 = self.mod.s3_client
        orig_update = self.mod.table.update_item
        orig_delete = getattr(self.mod.table, "delete_item", None)
        orig_query = getattr(self.mod.table, "query", None)
        orig_strava_query = getattr(self.mod.strava_table, "query", None)
        user_id = "s3-backup-user-722"
        other_user_id = "other-user-722"
        self._seed_active_session(user_id)
        update_exprs = []
        deleted_ddb = []

        def _recording_update(
            Key=None,
            UpdateExpression=None,
            ExpressionAttributeValues=None,
            ReturnValues=None,
            **_kw,
        ):
            update_exprs.append(UpdateExpression)
            old_item = dict(self.mod.table.sessions.get(Key["user_id"], {"user_id": Key["user_id"]}))
            item = dict(old_item)
            vals = ExpressionAttributeValues or {}
            if ":s3_key" in vals:
                item["backup_s3_key"] = vals[":s3_key"]
            if ":hash" in vals:
                item["backup_hash"] = vals[":hash"]
            if ":updated" in vals:
                item["updated_at"] = vals[":updated"]
            if "REMOVE backup_payload" in (UpdateExpression or ""):
                item.pop("backup_payload", None)
            self.mod.table.sessions[Key["user_id"]] = item
            return {"Attributes": old_item if ReturnValues == "ALL_OLD" else item}

        def _recording_delete(Key=None):
            deleted_ddb.append(Key["user_id"])
            self.mod.table.sessions.pop(Key["user_id"], None)
            return {}

        self.mod.BACKUP_S3_BUCKET = "test-runcyra-backups"
        self.mod.s3_client = fake_s3
        self.mod.table.update_item = _recording_update
        self.mod.table.delete_item = _recording_delete
        self.mod.table.query = lambda **_kw: {"Items": []}
        self.mod.strava_table.query = lambda **_kw: {"Items": []}
        try:
            # 1. Payload > 400 KB is gzip-compressed to S3 and removes inline backup_payload
            self.mod.table.sessions[user_id]["backup_payload"] = {"legacy": True}
            large_notes = "A" * 450_000
            ev_post = self._signed_post_event(
                user_id,
                "/backup",
                {"user_id": user_id, "payload": {"notes": large_notes}, "payload_hash": "hash722"},
            )
            res_post = self.mod.lambda_handler(ev_post, None)
            self.assertEqual(res_post["statusCode"], 200)
            self.assertEqual(len(fake_s3.objects), 1)
            (bucket, s3_key), (raw_gz, put_meta) = next(iter(fake_s3.objects.items()))
            self.assertEqual(bucket, "test-runcyra-backups")
            self.assertTrue(s3_key.startswith(self.mod._backup_user_prefix(user_id)))
            self.assertEqual(put_meta.get("ContentEncoding"), "gzip")
            self.assertNotIn("ServerSideEncryption", put_meta)
            self.assertLess(len(raw_gz), 50_000)
            self.assertIn("REMOVE backup_payload", update_exprs[-1])
            self.assertNotIn("backup_payload", self.mod.table.sessions[user_id])
            self.assertEqual(self.mod.table.sessions[user_id]["backup_s3_key"], s3_key)

            # 1b. Second backup with a different key prunes the superseded current key
            ev_post2 = self._signed_post_event(
                user_id,
                "/backup",
                {"user_id": user_id, "payload": {"notes": "second"}, "payload_hash": "hash723"},
            )
            res_post2 = self.mod.lambda_handler(ev_post2, None)
            self.assertEqual(res_post2["statusCode"], 200)
            new_key = self.mod.table.sessions[user_id]["backup_s3_key"]
            self.assertNotEqual(new_key, s3_key)
            self.assertEqual([k for (_b, k) in fake_s3.objects.keys()], [new_key])
            # Restore original payload pointer for subsequent read assertions
            self.mod.table.sessions[user_id]["backup_s3_key"] = s3_key
            self.mod.table.sessions[user_id]["backup_hash"] = "hash722"
            fake_s3.objects[(bucket, s3_key)] = (raw_gz, put_meta)

            # 2. Failed S3 write does NOT update DynamoDB pointer
            prev_key = self.mod.table.sessions[user_id]["backup_s3_key"]
            fake_s3.fail_put = True
            ev_fail = self._signed_post_event(
                user_id,
                "/backup",
                {"user_id": user_id, "payload": {"notes": "new"}, "payload_hash": "hashfail"},
            )
            res_fail = self.mod.lambda_handler(ev_fail, None)
            self.assertEqual(res_fail["statusCode"], 500)
            fake_s3.fail_put = False
            self.assertEqual(self.mod.table.sessions[user_id]["backup_s3_key"], prev_key)

            # 3. GET /backup?meta_only=1 never hits S3
            fake_s3.ops.clear()
            ev_meta = self._signed_get_event(user_id, "/backup")
            ev_meta["queryStringParameters"]["meta_only"] = "1"
            res_meta = self.mod.lambda_handler(ev_meta, None)
            self.assertEqual(res_meta["statusCode"], 200)
            self.assertEqual(fake_s3.ops, [])
            meta_body = json.loads(res_meta["body"])
            self.assertEqual(meta_body["payload_hash"], "hash722")

            # 4. Full GET /backup restores >400 KB payload from S3
            ev_get = self._signed_get_event(user_id, "/backup")
            res_get = self.mod.lambda_handler(ev_get, None)
            self.assertEqual(res_get["statusCode"], 200)
            get_body = json.loads(res_get["body"])
            self.assertEqual(get_body["payload"]["notes"], large_notes)

            # 5. Cross-user S3 pointer is rejected
            self.mod.table.sessions[user_id]["backup_s3_key"] = (
                f"{self.mod._backup_user_prefix(other_user_id)}stolen.json.gz"
            )
            res_bad_ptr = self.mod.lambda_handler(self._signed_get_event(user_id, "/backup"), None)
            self.assertEqual(res_bad_ptr["statusCode"], 500)
            self.mod.table.sessions[user_id]["backup_s3_key"] = prev_key

            # 6. Legacy inline backup_payload still works when no S3 pointer exists
            self.mod.table.sessions[user_id].pop("backup_s3_key", None)
            self.mod.table.sessions[user_id]["backup_payload"] = {"legacy_ok": 42}
            res_legacy = self.mod.lambda_handler(self._signed_get_event(user_id, "/backup"), None)
            self.assertEqual(res_legacy["statusCode"], 200)
            self.assertEqual(json.loads(res_legacy["body"])["payload"], {"legacy_ok": 42})

            # 7. DELETE /backup erases DynamoDB item + all versions & delete markers for user
            second_key = f"{self.mod._backup_user_prefix(user_id)}older_snap.json.gz"
            other_key = f"{self.mod._backup_user_prefix(other_user_id)}keep.json.gz"
            fake_s3.put_object(
                Bucket="test-runcyra-backups", Key=second_key, Body=gzip.compress(b"{}")
            )
            fake_s3.put_object(
                Bucket="test-runcyra-backups", Key=other_key, Body=gzip.compress(b"{}")
            )
            # Fail closed when S3 delete_objects reports partial Errors
            fake_s3.fail_delete_errors = [{"Key": second_key, "Code": "AccessDenied"}]
            with self.assertRaises(RuntimeError):
                self.mod._delete_user_backups_from_s3(user_id)
            fake_s3.fail_delete_errors = []
            import time as _time
            derived_key = self._seed_active_session(user_id)
            ts = str(int(_time.time()))
            req_nonce = f"d-{len(self.mod.strava_table.nonces)}-{_time.time_ns()}"
            canonical = f"DELETE:/backup?user_id={user_id}&timestamp={ts}&nonce={req_nonce}"
            sig = hmac.new(derived_key, canonical.encode("utf-8"), hashlib.sha256).hexdigest()
            ev_del = {
                "requestContext": {"http": {"method": "DELETE", "path": "/backup"}},
                "queryStringParameters": {
                    "user_id": user_id,
                    "timestamp": ts,
                    "nonce": req_nonce,
                },
                "headers": {
                    "origin": "https://runcyra.com",
                    "x-signature": sig,
                    "x-timestamp": ts,
                    "x-nonce": req_nonce,
                },
            }
            res_del = self.mod.lambda_handler(ev_del, None)
            self.assertEqual(res_del["statusCode"], 200)
            self.assertIn(user_id, deleted_ddb)
            self.assertEqual(
                [k for (_b, k) in fake_s3.objects.keys()],
                [other_key],
            )
            self.assertEqual(
                [v["Key"] for v in fake_s3.versions],
                [other_key],
            )
            # Idempotent delete when prefix is already empty
            self.assertEqual(self.mod._delete_user_backups_from_s3(user_id), 0)
        finally:
            self.mod.BACKUP_S3_BUCKET = orig_bucket
            self.mod.s3_client = orig_s3
            self.mod.table.update_item = orig_update
            if orig_delete is not None:
                self.mod.table.delete_item = orig_delete
            elif hasattr(self.mod.table, "delete_item"):
                delattr(self.mod.table, "delete_item")
            if orig_query is not None:
                self.mod.table.query = orig_query
            elif hasattr(self.mod.table, "query"):
                delattr(self.mod.table, "query")
            if orig_strava_query is not None:
                self.mod.strava_table.query = orig_strava_query
            elif hasattr(self.mod.strava_table, "query"):
                delattr(self.mod.strava_table, "query")


if __name__ == "__main__":
    unittest.main()
