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

    def _signed_post_event(self, user_id, path, payload_dict):
        import json as _json
        import time

        session_nonce = "sess-nonce-telemetry"
        existing = dict(self.mod.table.sessions.get(user_id) or {})
        existing.update(
            {
                "user_id": user_id,
                "session_nonce": session_nonce,
                "session_expires_at": int(time.time()) + 3600,
            }
        )
        self.mod.table.sessions[user_id] = existing
        derived_key = hmac.new(
            self.mod.SESSION_SECRET,
            f"{user_id}:{session_nonce}".encode("utf-8"),
            hashlib.sha256,
        ).hexdigest().encode("utf-8")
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


if __name__ == "__main__":
    unittest.main()
