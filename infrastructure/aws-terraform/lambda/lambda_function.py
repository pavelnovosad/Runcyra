import base64
import gzip
import json
import re
import secrets
import boto3
import time
import urllib.parse
import urllib3
import hmac
import hashlib
import os
import redis
from decimal import Decimal
from boto3.dynamodb.conditions import Key
from botocore.exceptions import ClientError

try:
    from botocore.config import Config as BotoConfig
except ImportError:
    BotoConfig = None

try:
    from boto3.dynamodb.types import TypeSerializer as _DynamoTypeSerializer
except ImportError:
    _DynamoTypeSerializer = None

_HTTP_POOL = urllib3.PoolManager(num_pools=4, maxsize=10, retries=False)
_BOTO_CONFIG = (
    BotoConfig(
        connect_timeout=2,
        read_timeout=3,
        retries={'max_attempts': 2, 'mode': 'standard'},
    )
    if BotoConfig is not None
    else None
)


def _serialize_ddb_item(item):
    if _DynamoTypeSerializer is not None:
        serializer = _DynamoTypeSerializer()
        return {k: serializer.serialize(v) for k, v in item.items()}

    def _to_av(val):
        if isinstance(val, bool):
            return {'BOOL': val}
        if isinstance(val, (int, float, Decimal)):
            return {'N': str(val)}
        if val is None:
            return {'NULL': True}
        return {'S': str(val)}

    return {k: _to_av(v) for k, v in item.items()}


def _http_request_json(method, url, headers=None, body=None, timeout=4.0):
    timeout_val = max(0.5, float(timeout))
    resp = _HTTP_POOL.request(
        method,
        url,
        headers=headers,
        body=body,
        timeout=urllib3.Timeout(connect=min(2.0, timeout_val), read=timeout_val),
    )
    raw = resp.data.decode('utf-8') if resp.data else ''
    parsed = json.loads(raw) if raw else None
    return resp.status, parsed


def _remaining_strava_timeout(context, max_timeout=4.0, reserve_ms=2500):
    if context is None or not callable(getattr(context, 'get_remaining_time_in_millis', None)):
        return float(max_timeout)
    try:
        remaining_ms = int(context.get_remaining_time_in_millis())
    except Exception:
        return float(max_timeout)
    available_sec = (remaining_ms - reserve_ms) / 1000.0
    if available_sec < 0.5:
        return None
    return min(float(max_timeout), available_sec)


# Initialize DynamoDB client from Terraform-injected environment variables
AWS_REGION = os.environ.get('AWS_REGION', 'eu-west-1').strip() or 'eu-west-1'
_dynamodb_kwargs = {'region_name': AWS_REGION}
if _BOTO_CONFIG is not None:
    _dynamodb_kwargs['config'] = _BOTO_CONFIG
dynamodb = boto3.resource('dynamodb', **_dynamodb_kwargs)
TABLE_NAME = (
    os.environ.get('DYNAMODB_TABLE', 'runcyra_athlete_profiles').strip()
    or 'runcyra_athlete_profiles'
)
table = dynamodb.Table(TABLE_NAME)

STRAVA_AUTH_TABLE = (
    os.environ.get('STRAVA_AUTH_TABLE', 'runcyra_strava_auth_codes').strip()
    or 'runcyra_strava_auth_codes'
)
strava_table = dynamodb.Table(STRAVA_AUTH_TABLE)

BACKUP_S3_BUCKET = os.environ.get('BACKUP_S3_BUCKET', '').strip()
s3_client = None


def _get_s3_client():
    global s3_client
    if s3_client is not None:
        return s3_client
    s3_kwargs = {'region_name': AWS_REGION}
    if _BOTO_CONFIG is not None:
        s3_kwargs['config'] = _BOTO_CONFIG
    s3_client = boto3.client('s3', **s3_kwargs)
    return s3_client


def _backup_user_prefix(user_id):
    digest = hashlib.sha256(str(user_id).encode('utf-8')).hexdigest()
    return f"backups/{digest}/"


def _write_backup_to_s3(user_id, backup_payload, payload_hash, updated_at_ts):
    bucket = BACKUP_S3_BUCKET or os.environ.get('BACKUP_S3_BUCKET', '').strip()
    if not bucket:
        return None
    raw_bytes = json.dumps(
        backup_payload,
        separators=(',', ':'),
        default=str,
    ).encode('utf-8')
    compressed = gzip.compress(raw_bytes)
    safe_suffix = re.sub(r'[^A-Za-z0-9_-]', '', (payload_hash or ''))[:24]
    if not safe_suffix:
        safe_suffix = hashlib.sha256(raw_bytes).hexdigest()[:16]
    s3_key = f"{_backup_user_prefix(user_id)}{updated_at_ts}_{safe_suffix}.json.gz"
    _get_s3_client().put_object(
        Bucket=bucket,
        Key=s3_key,
        Body=compressed,
        ContentType='application/json',
        ContentEncoding='gzip',
    )
    return s3_key


def _read_backup_from_s3(user_id, s3_key):
    bucket = BACKUP_S3_BUCKET or os.environ.get('BACKUP_S3_BUCKET', '').strip()
    if not bucket or not isinstance(s3_key, str) or not s3_key:
        return None
    expected_prefix = _backup_user_prefix(user_id)
    if not s3_key.startswith(expected_prefix):
        raise ValueError("Invalid backup S3 key prefix for user.")
    resp = _get_s3_client().get_object(Bucket=bucket, Key=s3_key)
    body = resp['Body'].read()
    if isinstance(body, str):
        body = body.encode('utf-8')
    if body[:2] == b'\x1f\x8b' or resp.get('ContentEncoding') == 'gzip':
        body = gzip.decompress(body)
    return json.loads(body.decode('utf-8'))


def _prune_superseded_backup_key(user_id, old_key, new_key):
    """Best-effort deletion of the superseded backup key after DynamoDB commit."""
    bucket = BACKUP_S3_BUCKET or os.environ.get('BACKUP_S3_BUCKET', '').strip()
    if not bucket or not isinstance(old_key, str) or not old_key:
        return False
    if old_key == new_key:
        return False
    if not old_key.startswith(_backup_user_prefix(user_id)):
        return False
    try:
        _get_s3_client().delete_object(Bucket=bucket, Key=old_key)
        return True
    except Exception as err:
        print(f"[BACKUP] Warning: failed to prune superseded key for user: {err}")
        return False


def _delete_user_backups_from_s3(user_id):
    bucket = BACKUP_S3_BUCKET or os.environ.get('BACKUP_S3_BUCKET', '').strip()
    if not bucket:
        return 0
    prefix = _backup_user_prefix(user_id)
    client = _get_s3_client()
    deleted_count = 0
    list_kwargs = {'Bucket': bucket, 'Prefix': prefix}
    while True:
        try:
            resp = client.list_object_versions(**list_kwargs)
        except ClientError as err:
            code = str((err.response or {}).get('Error', {}).get('Code', ''))
            if code in ('NoSuchBucket', 'NoSuchKey', '404'):
                return deleted_count
            raise
        targets = []
        for obj in resp.get('Versions') or []:
            key = obj.get('Key')
            vid = obj.get('VersionId')
            if key:
                entry = {'Key': key}
                if vid:
                    entry['VersionId'] = vid
                targets.append(entry)
        for dm in resp.get('DeleteMarkers') or []:
            key = dm.get('Key')
            vid = dm.get('VersionId')
            if key:
                entry = {'Key': key}
                if vid:
                    entry['VersionId'] = vid
                targets.append(entry)
        for idx in range(0, len(targets), 1000):
            batch = targets[idx : idx + 1000]
            del_resp = client.delete_objects(
                Bucket=bucket,
                Delete={'Objects': batch, 'Quiet': True},
            )
            errors = (del_resp or {}).get('Errors') or []
            if errors:
                raise RuntimeError(
                    f"S3 versioned backup delete failed with {len(errors)} error(s)."
                )
            deleted_count += len(batch)
        if not resp.get('IsTruncated'):
            break
        next_key = resp.get('NextKeyMarker')
        next_vid = resp.get('NextVersionIdMarker')
        if not next_key and not next_vid:
            break
        if next_key:
            list_kwargs['KeyMarker'] = next_key
        if next_vid:
            list_kwargs['VersionIdMarker'] = next_vid
    return deleted_count

_RUNTIME_SECRETS = {}


def _load_runtime_secrets():
    """Hydrate runtime secrets from AWS Secrets Manager (LAMBDA_SECRETS_ARN) on cold start."""
    global _RUNTIME_SECRETS
    if _RUNTIME_SECRETS:
        return _RUNTIME_SECRETS
    secret_arn = os.environ.get('LAMBDA_SECRETS_ARN', '').strip()
    if not secret_arn:
        return _RUNTIME_SECRETS
    try:
        _sm_kwargs = {'region_name': os.environ.get('AWS_REGION', 'eu-west-1')}
        if _BOTO_CONFIG is not None:
            _sm_kwargs['config'] = _BOTO_CONFIG
        sm_client = boto3.client('secretsmanager', **_sm_kwargs)
        resp = sm_client.get_secret_value(SecretId=secret_arn)
        raw_secret = resp.get('SecretString') or '{}'
        parsed = json.loads(raw_secret)
        if isinstance(parsed, dict):
            _RUNTIME_SECRETS = {
                str(k): str(v) for k, v in parsed.items() if v is not None
            }
    except Exception as exc:
        print(f"ERROR: Failed to hydrate LAMBDA_SECRETS_ARN: {type(exc).__name__}")
    return _RUNTIME_SECRETS


def _get_runtime_secret(name):
    secrets_map = _load_runtime_secrets()
    val = secrets_map.get(name) or os.environ.get(name, '')
    return str(val).strip() if val else ''


# Cryptographic secret keys (shared master key for /login; distinct SESSION_SECRET for per-user sessions)
_raw_hmac_secret = _get_runtime_secret('HMAC_SECRET_KEY')
if not _raw_hmac_secret:
    print("ERROR: HMAC_SECRET_KEY is not configured.")
SECRET_KEY = _raw_hmac_secret.encode('utf-8') if _raw_hmac_secret else b''

_raw_session_secret = _get_runtime_secret('SESSION_SECRET')
if not _raw_session_secret:
    print("ERROR: SESSION_SECRET is not configured.")
SESSION_SECRET = _raw_session_secret.encode('utf-8') if _raw_session_secret else b''


# Initialize ElastiCache Redis client lazily
REDIS_HOST = os.environ.get('REDIS_HOST')
REDIS_PORT = int(os.environ.get('REDIS_PORT', 6379))
REDIS_AUTH_TOKEN = _get_runtime_secret('REDIS_AUTH_TOKEN') or None
REDIS_TLS = os.environ.get('REDIS_TLS', 'false').lower() == 'true'
redis_client = None

if REDIS_HOST:
    try:
        redis_client = redis.Redis(
            host=REDIS_HOST,
            port=REDIS_PORT,
            password=REDIS_AUTH_TOKEN,
            ssl=REDIS_TLS,
            db=0,
            socket_timeout=2,
            decode_responses=True
        )
        print(f"Redis Client successfully connected to {REDIS_HOST}:{REDIS_PORT} (tls={REDIS_TLS})")
    except Exception as redis_err:
        print(f"Failed to connect to Redis: {redis_err}")

# Helper class to convert Decimal to float/int for JSON serialization
class DecimalEncoder(json.JSONEncoder):
    def default(self, obj):
        if isinstance(obj, Decimal):
            if obj % 1 == 0:
                return int(obj)
            return float(obj)
        return super(DecimalEncoder, self).default(obj)


STRAVA_TOKEN_ENC_PREFIX = 'enc:v1:'


def _derive_strava_enc_keys():
    master = SESSION_SECRET or SECRET_KEY
    if not master:
        raise RuntimeError('SESSION_SECRET or HMAC_SECRET_KEY is required to encrypt Strava tokens')
    enc_key = hmac.new(master, b'runcyra-strava-enc-v1', hashlib.sha256).digest()
    mac_key = hmac.new(master, b'runcyra-strava-mac-v1', hashlib.sha256).digest()
    return enc_key, mac_key


def _xor_keystream(enc_key, nonce, length):
    stream = bytearray()
    counter = 0
    while len(stream) < length:
        block = hmac.new(
            enc_key,
            nonce + counter.to_bytes(4, 'big'),
            hashlib.sha256,
        ).digest()
        stream.extend(block)
        counter += 1
    return bytes(stream[:length])


def _encrypt_strava_token(plaintext):
    if not plaintext:
        return plaintext
    text = str(plaintext)
    if text.startswith(STRAVA_TOKEN_ENC_PREFIX):
        return text
    enc_key, mac_key = _derive_strava_enc_keys()
    nonce = secrets.token_bytes(16)
    pt_bytes = text.encode('utf-8')
    ks = _xor_keystream(enc_key, nonce, len(pt_bytes))
    ct = bytes(a ^ b for a, b in zip(pt_bytes, ks))
    mac = hmac.new(mac_key, b'enc:v1:' + nonce + ct, hashlib.sha256).digest()
    nonce_b64 = base64.urlsafe_b64encode(nonce).rstrip(b'=').decode('ascii')
    mac_b64 = base64.urlsafe_b64encode(mac).rstrip(b'=').decode('ascii')
    ct_b64 = base64.urlsafe_b64encode(ct).rstrip(b'=').decode('ascii')
    return f'{STRAVA_TOKEN_ENC_PREFIX}{nonce_b64}:{mac_b64}:{ct_b64}'


def _decrypt_strava_token(value):
    if not value:
        return value
    text = str(value)
    if not text.startswith(STRAVA_TOKEN_ENC_PREFIX):
        return text
    parts = text[len(STRAVA_TOKEN_ENC_PREFIX):].split(':')
    if len(parts) != 3:
        raise ValueError('Malformed encrypted Strava token envelope')

    def _b64d(s):
        return base64.urlsafe_b64decode(s + '=' * (-len(s) % 4))

    nonce = _b64d(parts[0])
    mac = _b64d(parts[1])
    ct = _b64d(parts[2])
    enc_key, mac_key = _derive_strava_enc_keys()
    expected_mac = hmac.new(mac_key, b'enc:v1:' + nonce + ct, hashlib.sha256).digest()
    if not hmac.compare_digest(mac, expected_mac):
        raise ValueError('Encrypted Strava token MAC verification failed')
    ks = _xor_keystream(enc_key, nonce, len(ct))
    pt_bytes = bytes(a ^ b for a, b in zip(ct, ks))
    return pt_bytes.decode('utf-8')

ALLOWED_ORIGINS = {
    'https://athletics-ivory.vercel.app',
    'https://runcyra.com'
}

def get_cors_origin(event):
    if not event:
        return 'https://runcyra.com'
    headers = event.get('headers', {}) or {}
    origin = headers.get('origin') or headers.get('Origin', '')
    if origin in ALLOWED_ORIGINS:
        return origin
    return 'https://runcyra.com'

def respond(status_code, body, event=None):
    origin = get_cors_origin(event)
    return {
        'statusCode': status_code,
        'headers': {
            'Content-Type': 'application/json',
            'Access-Control-Allow-Origin': origin,
            'Access-Control-Allow-Headers': 'Content-Type,X-Amz-Date,Authorization,X-Api-Key,X-Amz-Security-Token,X-Signature',
            'Access-Control-Allow-Methods': 'GET,POST,DELETE,OPTIONS'
        },
        'body': json.dumps(body, cls=DecimalEncoder)
    }

def respond_html(status_code, html_content, event=None):
    origin = get_cors_origin(event)
    return {
        'statusCode': status_code,
        'headers': {
            'Content-Type': 'text/html',
            'Content-Security-Policy': "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'",
            'Referrer-Policy': 'no-referrer',
            'X-Content-Type-Options': 'nosniff',
            'X-Frame-Options': 'DENY',
            'Access-Control-Allow-Origin': origin,
            'Access-Control-Allow-Headers': 'Content-Type,X-Amz-Date,Authorization,X-Api-Key,X-Amz-Security-Token,X-Signature',
            'Access-Control-Allow-Methods': 'GET,POST,DELETE,OPTIONS'
        },
        'body': html_content
    }


def _clamp_decimal(value, min_val, max_val, default_val):
    try:
        dec = Decimal(str(value))
        if not dec.is_finite():
            return Decimal(str(default_val))
        return max(Decimal(str(min_val)), min(Decimal(str(max_val)), dec))
    except Exception:
        return Decimal(str(default_val))


def exchange_strava_code(code):
    client_id = os.environ.get("STRAVA_CLIENT_ID", "").strip()
    client_secret = _get_runtime_secret("STRAVA_CLIENT_SECRET")
    if not client_id or not client_secret:
        print("ERROR: STRAVA_CLIENT_ID / STRAVA_CLIENT_SECRET environment variables are not configured.")
        return None
    strava_url = "https://www.strava.com/oauth/token"
    payload = {
        "client_id": client_id,
        "client_secret": client_secret,
        "code": code,
        "grant_type": "authorization_code"
    }
    data = json.dumps(payload).encode('utf-8')
    try:
        status_code, parsed = _http_request_json(
            'POST',
            strava_url,
            body=data,
            headers={"Content-Type": "application/json"},
            timeout=5.0,
        )
        if 200 <= status_code < 300:
            return parsed
        print(f"Strava Token Exchange failed: HTTP {status_code}")
        return None
    except Exception as exc:
        print(f"Strava Token Exchange failed: {type(exc).__name__}")
        return None


def _get_oauth_callback_origin():
    origin = os.environ.get('OAUTH_CALLBACK_ORIGIN', 'https://runcyra.com').strip().rstrip('/')
    if not origin.startswith('https://'):
        raise ValueError('OAUTH_CALLBACK_ORIGIN must start with https://')
    return origin


def _refresh_strava_access_token(refresh_token, timeout=4.0):
    if not refresh_token:
        return None
    client_id = os.environ.get("STRAVA_CLIENT_ID", "").strip()
    client_secret = _get_runtime_secret("STRAVA_CLIENT_SECRET")
    if not client_id or not client_secret:
        return None
    payload = {
        "client_id": client_id,
        "client_secret": client_secret,
        "refresh_token": refresh_token,
        "grant_type": "refresh_token",
    }
    try:
        status_code, parsed = _http_request_json(
            'POST',
            "https://www.strava.com/oauth/token",
            body=json.dumps(payload).encode('utf-8'),
            headers={"Content-Type": "application/json"},
            timeout=timeout,
        )
        if 200 <= status_code < 300:
            return parsed
        print(f"Strava Token Refresh failed: HTTP {status_code}")
        return None
    except Exception as exc:
        print(f"Strava Token Refresh failed: {type(exc).__name__}")
        return None


def _fetch_strava_activity(access_token, activity_id, timeout=4.0):
    if not access_token or not activity_id:
        return 400, None
    url = f"https://www.strava.com/api/v3/activities/{urllib.parse.quote(str(activity_id), safe='')}"
    try:
        status_code, parsed = _http_request_json(
            'GET',
            url,
            headers={"Authorization": f"Bearer {access_token}"},
            timeout=timeout,
        )
        if 200 <= status_code < 300:
            return status_code, parsed
        return status_code, None
    except Exception as exc:
        print(f"Strava Activity Fetch failed: {type(exc).__name__}")
        return 502, None


_APPLE_JWKS_URL = 'https://appleid.apple.com/auth/keys'
_APPLE_JWKS_CACHE = {'keys': [], 'fetched_at': 0.0}
_GOOGLE_JWKS_URL = 'https://www.googleapis.com/oauth2/v3/certs'
_GOOGLE_JWKS_CACHE = {'keys': [], 'fetched_at': 0.0}
_SESSION_CACHE_TTL_SECONDS = 300
_SHA256_DIGEST_INFO = bytes.fromhex('3031300d060960864801650304020105000420')


def _b64url_decode(data):
    padded = data + '=' * ((4 - len(data) % 4) % 4)
    return base64.urlsafe_b64decode(padded.encode('ascii'))


_JWKS_FORCE_REFRESH_COOLDOWN_SECONDS = 60


def _get_jwks(url, cache, provider_label, force_refresh=False):
    now = time.time()
    if cache['keys']:
        if not force_refresh and (now - cache['fetched_at'] < 3600):
            return cache['keys']
        last_force = cache.get('last_force_refresh_at', 0.0)
        if force_refresh and (now - last_force < _JWKS_FORCE_REFRESH_COOLDOWN_SECONDS):
            return cache['keys']
    if force_refresh:
        cache['last_force_refresh_at'] = now
    status_code, data = _http_request_json('GET', url, timeout=5.0)
    if not (200 <= status_code < 300) or not isinstance(data, dict):
        raise ValueError(f'Failed to fetch {provider_label} JWKS: HTTP {status_code}')
    keys = data.get('keys') or []
    cache['keys'] = keys
    cache['fetched_at'] = now
    return keys


def _get_apple_jwks(force_refresh=False):
    return _get_jwks(_APPLE_JWKS_URL, _APPLE_JWKS_CACHE, 'Apple', force_refresh=force_refresh)


def _get_google_jwks(force_refresh=False):
    return _get_jwks(_GOOGLE_JWKS_URL, _GOOGLE_JWKS_CACHE, 'Google', force_refresh=force_refresh)


def _verify_oidc_rs256_jwt(identity_token, jwks_getter, allowed_issuers, allowed_client_ids, provider_label):
    """Verify an RS256 OIDC JWT against cached provider JWKS using pure stdlib RFC 8017."""
    parts = identity_token.split('.')
    if len(parts) != 3:
        raise ValueError('Malformed JWT structure')

    header = json.loads(_b64url_decode(parts[0]).decode('utf-8'))
    claims = json.loads(_b64url_decode(parts[1]).decode('utf-8'))
    signature = _b64url_decode(parts[2])

    if header.get('alg') != 'RS256' or not header.get('kid'):
        raise ValueError(f'Unsupported {provider_label} token algorithm or missing kid')

    kid = header['kid']
    keys = jwks_getter()
    jwk = next((k for k in keys if k.get('kid') == kid), None)
    if jwk is None:
        keys = jwks_getter(force_refresh=True)
        jwk = next((k for k in keys if k.get('kid') == kid), None)
    if jwk is None:
        raise ValueError(f'{provider_label} signing key not found for kid')

    n_bytes = _b64url_decode(jwk['n'])
    e_bytes = _b64url_decode(jwk['e'])
    n = int.from_bytes(n_bytes, 'big')
    e = int.from_bytes(e_bytes, 'big')
    k_len = len(n_bytes)
    if len(signature) != k_len:
        raise ValueError('Invalid RSA signature length')

    em_int = pow(int.from_bytes(signature, 'big'), e, n)
    em = em_int.to_bytes(k_len, 'big')
    signing_input = f'{parts[0]}.{parts[1]}'.encode('ascii')
    digest = hashlib.sha256(signing_input).digest()
    t = _SHA256_DIGEST_INFO + digest
    ps_len = k_len - len(t) - 3
    if ps_len < 8:
        raise ValueError('RSA key size too small')
    expected_em = b'\x00\x01' + (b'\xff' * ps_len) + b'\x00' + t
    if not hmac.compare_digest(em, expected_em):
        raise ValueError(f'{provider_label} identity token signature verification failed')

    if claims.get('iss') not in allowed_issuers:
        raise ValueError(f'Invalid {provider_label} issuer')
    if claims.get('aud') not in allowed_client_ids:
        raise ValueError(f'Invalid {provider_label} audience')
    if int(claims.get('exp', 0)) <= int(time.time()):
        raise ValueError(f'{provider_label} identity token expired')
    if not claims.get('sub'):
        raise ValueError(f'Missing {provider_label} subject claim')
    return claims


def verify_apple_identity_token(identity_token, allowed_client_ids):
    """Verify Apple Sign-In RS256 identity token against Apple JWKS using pure stdlib RFC 8017."""
    return _verify_oidc_rs256_jwt(
        identity_token,
        _get_apple_jwks,
        {'https://appleid.apple.com'},
        allowed_client_ids,
        'Apple',
    )


def verify_google_identity_token(id_token, allowed_client_ids):
    """Verify Google Sign-In RS256 ID token locally against cached Google JWKS."""
    claims = _verify_oidc_rs256_jwt(
        id_token,
        _get_google_jwks,
        {'https://accounts.google.com', 'accounts.google.com'},
        allowed_client_ids,
        'Google',
    )
    if claims.get('email_verified') not in (True, 'true', 'True'):
        raise ValueError('Google account email is not verified')
    return claims


def _consume_request_nonce(nonce, ttl_seconds=600):
    """Records a single-use request nonce atomically to prevent HMAC replay across verbs/routes."""
    if not nonce or not isinstance(nonce, str):
        return False
    cleaned = nonce.strip()
    if not re.fullmatch(r'[A-Za-z0-9._-]{12,128}', cleaned):
        print("Verification Failed: Invalid X-Nonce format.")
        return False

    if redis_client is not None:
        try:
            stored = redis_client.set(
                f'runcyra:nonce:{cleaned}',
                '1',
                nx=True,
                ex=int(ttl_seconds),
            )
            if not stored:
                print("Verification Failed: Replayed X-Nonce (Redis).")
                return False
            return True
        except Exception as err:
            print(f"Nonce store Redis error ({type(err).__name__}), falling back to DynamoDB.")

    try:
        strava_table.put_item(
            Item={
                'state': f'nonce#{cleaned}',
                'expires_at': int(time.time()) + int(ttl_seconds),
            },
            ConditionExpression='attribute_not_exists(#s)',
            ExpressionAttributeNames={'#s': 'state'},
        )
        return True
    except ClientError as err:
        if err.response.get('Error', {}).get('Code') == 'ConditionalCheckFailedException':
            print("Verification Failed: Replayed X-Nonce (DynamoDB).")
        else:
            print(f"Verification Failed: Nonce store DynamoDB error: {err}")
        return False
    except Exception as err:
        print(f"Verification Failed: Nonce store unexpected error: {err}")
        return False


def _session_cache_key(user_id):
    return f'runcyra:sess:{user_id}'


def _write_session_cache(user_id, session_nonce, expires_at):
    if redis_client is None or not user_id or not session_nonce:
        return
    try:
        ttl = min(_SESSION_CACHE_TTL_SECONDS, int(expires_at) - int(time.time()))
        if ttl > 0:
            redis_client.set(
                _session_cache_key(user_id),
                json.dumps({'n': session_nonce, 'e': int(expires_at)}),
                ex=ttl,
            )
    except Exception:
        pass


def _invalidate_session_cache(user_id):
    if redis_client is None or not user_id:
        return
    try:
        redis_client.delete(_session_cache_key(user_id))
    except Exception:
        pass


def verify_login_request(event, parsed_body_out=None):
    """Validates freshness and single-use nonce for POST /login before OIDC verification.

    Mobile binaries intentionally do not embed a static master HMAC secret;
    authentication on POST /login is enforced by cryptographic Google/Apple
    OIDC ID token verification immediately after this anti-replay gate.
    """
    headers = event.get('headers', {}) or {}
    client_timestamp = headers.get('x-timestamp') or headers.get('X-Timestamp')
    client_nonce = (headers.get('x-nonce') or headers.get('X-Nonce') or '').strip()

    if not client_timestamp:
        print("Login Verification Failed: Missing X-Timestamp header.")
        return False

    if not client_nonce or len(client_nonce) > 128:
        print("Login Verification Failed: Missing or invalid X-Nonce header.")
        return False

    try:
        ts_val = int(client_timestamp)
        now_val = int(time.time())
        if abs(now_val - ts_val) > 300:
            print(
                f"Login Verification Failed: POST /login expired. ClientTime={ts_val}, ServerTime={now_val}"
            )
            return False
    except Exception:
        print("Login Verification Failed: Invalid timestamp header.")
        return False

    body_str = event.get('body', '')
    if isinstance(parsed_body_out, dict):
        parsed_body_out['nonce'] = client_nonce
        if body_str:
            try:
                parsed_body_out['body'] = json.loads(body_str, parse_float=Decimal)
            except Exception:
                pass
    return True


def verify_hmac(event, path, parsed_body_out=None):
    """Verifies that the incoming request payload has a valid HMAC-SHA256 signature."""
    headers = event.get('headers', {}) or {}
    http_method = (
        event.get('requestContext', {}).get('http', {}).get('method')
        or event.get('httpMethod')
        or 'POST'
    ).strip().upper()
    client_signature = headers.get('x-signature') or headers.get('X-Signature')
    client_timestamp = headers.get('x-timestamp') or headers.get('X-Timestamp')
    client_nonce = (headers.get('x-nonce') or headers.get('X-Nonce') or '').strip()

    if not SECRET_KEY:
        print("Verification Failed: HMAC_SECRET_KEY is not configured.")
        return False

    if not client_signature:
        print("Verification Failed: Missing X-Signature header.")
        return False

    if not client_timestamp:
        print("Verification Failed: Missing X-Timestamp header.")
        return False

    if not client_nonce:
        print("Verification Failed: Missing X-Nonce header.")
        return False

    # Enforce strict freshness window (±5 minutes)
    try:
        ts_val = int(client_timestamp)
        now_val = int(time.time())
        if abs(now_val - ts_val) > 300:
            print(f"Verification Failed: POST request expired. ClientTime={ts_val}, ServerTime={now_val}")
            return False
    except Exception:
        print("Verification Failed: Invalid timestamp header.")
        return False

    body_str = event.get('body', '')
    parsed_body = None

    # Secure dynamic key derivation logic
    if path == '/login':
        # Login endpoint uses master key before session issuance
        key = SECRET_KEY
    else:
        if not SESSION_SECRET:
            print("Verification Failed: SESSION_SECRET is not configured.")
            return False
        # Other POST routes use derived session key based on user_id (parse JSON once)
        try:
            parsed_body = json.loads(body_str, parse_float=Decimal)
            user_id = parsed_body.get('user_id') if isinstance(parsed_body, dict) else None
            if not user_id:
                print("Verification Failed: Missing user_id in payload for HMAC verification.")
                return False
            key = _get_active_session_key(user_id)
            if key is None:
                return False
        except Exception as derivation_err:
            print(f"Verification Failed: Key derivation parse exception: {derivation_err}")
            return False

    canonical_payload = f"{http_method}:{path}:{body_str}:{client_timestamp}:{client_nonce}"
    expected_signature = hmac.new(key, canonical_payload.encode('utf-8'), hashlib.sha256).hexdigest()

    is_valid = hmac.compare_digest(client_signature, expected_signature)
    if not is_valid:
        print(f"Verification Failed: Signatures mismatch for {http_method} {path}.")
        return False

    if not _consume_request_nonce(client_nonce):
        return False

    if isinstance(parsed_body_out, dict):
        if parsed_body is not None:
            parsed_body_out['body'] = parsed_body
        elif body_str:
            try:
                parsed_body_out['body'] = json.loads(body_str, parse_float=Decimal)
            except Exception:
                pass
    return True


def _get_active_session_key(user_id):
    """Fails closed unless an unexpired server-side session nonce exists for user_id."""
    if not SESSION_SECRET or not user_id:
        return None
    if redis_client is not None:
        try:
            cached = redis_client.get(_session_cache_key(user_id))
            if cached:
                sess = json.loads(cached)
                cached_nonce = str(sess.get('n') or '').strip()
                cached_exp = sess.get('e')
                if cached_nonce and cached_exp is not None and int(cached_exp) > int(time.time()):
                    return hmac.new(
                        SESSION_SECRET,
                        f"{user_id}:{cached_nonce}".encode('utf-8'),
                        hashlib.sha256,
                    ).hexdigest().encode('utf-8')
        except Exception:
            pass
    try:
        res = table.get_item(
            Key={'user_id': user_id},
            ProjectionExpression='session_expires_at, session_nonce',
        )
        item = res.get('Item') or {}
        expires_at = item.get('session_expires_at')
        session_nonce = str(item.get('session_nonce') or '').strip()
        if not session_nonce or expires_at is None:
            print(f"Verification Failed: Missing active session nonce/expiry for user {user_id}.")
            return None
        if int(expires_at) <= int(time.time()):
            print(f"Verification Failed: Session expired or revoked for user {user_id}.")
            return None
        _write_session_cache(user_id, session_nonce, expires_at)
        return hmac.new(
            SESSION_SECRET,
            f"{user_id}:{session_nonce}".encode('utf-8'),
            hashlib.sha256,
        ).hexdigest().encode('utf-8')
    except Exception as err:
        print(f"Verification Failed: Session lookup error: {err}")
        return None


def _sign_strava_state(user_id, ttl_seconds=600):
    """Creates an HMAC-bound, short-lived OAuth state token for Strava."""
    if not SESSION_SECRET or not user_id:
        return None, 0
    nonce = secrets.token_hex(12)
    exp = int(time.time()) + int(ttl_seconds)
    msg = f"strava-state:{user_id}:{nonce}:{exp}".encode('utf-8')
    sig = hmac.new(SESSION_SECRET, msg, hashlib.sha256).hexdigest()[:32]
    return f"{user_id}:{nonce}:{exp}:{sig}", exp


def _verify_strava_state(state):
    """Verifies an HMAC-bound Strava OAuth state token and returns the bound user_id."""
    if not SESSION_SECRET or not state or not isinstance(state, str):
        return None
    parts = state.rsplit(':', 3)
    if len(parts) != 4:
        return None
    user_id, nonce, exp_str, sig = parts
    user_id = user_id.strip()
    if not user_id or not nonce:
        return None
    try:
        exp = int(exp_str)
    except (TypeError, ValueError):
        return None
    if exp <= int(time.time()):
        return None
    expected_sig = hmac.new(
        SESSION_SECRET,
        f"strava-state:{user_id}:{nonce}:{exp}".encode('utf-8'),
        hashlib.sha256,
    ).hexdigest()[:32]
    if not hmac.compare_digest(sig, expected_sig):
        return None
    return user_id

def verify_hmac_query(event, path):
    """Verifies method, path, timestamp, and single-use nonce for query-authenticated routes."""
    headers = event.get('headers', {}) or {}
    http_method = (
        event.get('requestContext', {}).get('http', {}).get('method')
        or event.get('httpMethod')
        or 'GET'
    ).strip().upper()
    client_signature = headers.get('x-signature') or headers.get('X-Signature')
    client_timestamp = headers.get('x-timestamp') or headers.get('X-Timestamp')

    if not SECRET_KEY:
        print("Verification Failed: HMAC_SECRET_KEY is not configured.")
        return False

    if not client_signature:
        print("Verification Failed: Missing X-Signature header on query request.")
        return False

    params = event.get('queryStringParameters', {}) or {}
    user_id = params.get('user_id')
    timestamp_param = params.get('timestamp')
    ts = client_timestamp or timestamp_param
    client_nonce = (headers.get('x-nonce') or headers.get('X-Nonce') or params.get('nonce') or '').strip()

    if not user_id:
        print("Verification Failed: Missing user_id parameter for query verification.")
        return False

    if not ts:
        print("Verification Failed: Missing timestamp parameter/header for query verification.")
        return False

    if not client_nonce:
        print("Verification Failed: Missing X-Nonce header/parameter for query verification.")
        return False

    # Enforce strict freshness window (±5 minutes)
    try:
        ts_val = int(ts)
        now_val = int(time.time())
        if abs(now_val - ts_val) > 300:
            print(f"Verification Failed: Query request expired. ClientTime={ts_val}, ServerTime={now_val}")
            return False
    except Exception:
        print("Verification Failed: Invalid query timestamp.")
        return False

    if not SESSION_SECRET:
        print("Verification Failed: SESSION_SECRET is not configured.")
        return False

    key = _get_active_session_key(user_id)
    if key is None:
        return False

    canonical_ts = f"{http_method}:{path}?user_id={user_id}&timestamp={ts}&nonce={client_nonce}"
    expected_signature = hmac.new(key, canonical_ts.encode('utf-8'), hashlib.sha256).hexdigest()

    is_valid = hmac.compare_digest(client_signature, expected_signature)
    if not is_valid:
        print(f"Verification Failed: Query signature mismatch for {http_method} {path}.")
        return False

    return _consume_request_nonce(client_nonce)


def public_user_ref(user_id):
    """Opaque, non-reversible reference for a user in public listings.

    The leaderboard used to return the raw user_id — the Google `sub` — which
    both identified athletes and handed out the exact keys needed to enumerate
    other endpoints. Clients compare this against their own derived session key
    instead, which they already hold.
    """
    if not user_id or not SESSION_SECRET:
        return ''
    return hmac.new(
        SESSION_SECRET, f"public-ref:{user_id}".encode('utf-8'), hashlib.sha256
    ).hexdigest()[:16]


def lambda_handler(event, context):
    # Bind the event into the responders so every reply gets CORS validation.
    #
    # These deliberately do NOT reuse the module-level names: assigning to
    # `respond` here would make it local for the whole function, so the very
    # first read of it raised UnboundLocalError on every invocation.
    def reply(status_code, body):
        return respond(status_code, body, event=event)

    def reply_html(status_code, html_content):
        return respond_html(status_code, html_content, event=event)

    # Handle CORS preflight OPTIONS request
    http_method = event.get('requestContext', {}).get('http', {}).get('method', 'GET')
    headers = event.get('headers', {})
    if http_method == 'OPTIONS':
        return reply(200, {'status': 'CORS authorized'})

    path = event.get('requestContext', {}).get('http', {}).get('path', '')
    print(f"Request: Method={http_method}, Path={path}")

    # Enforce strict cryptographical signature checks for all write requests (POST)
    # Only RevenueCat S2S Webhooks authenticate via RevenueCat Bearer token
    parsed_post_holder = {}
    if http_method == 'POST' and path != '/webhooks/revenuecat':
        if path == '/login':
            if not verify_login_request(event, parsed_body_out=parsed_post_holder):
                return reply(401, {'error': 'Unauthorized: Invalid login request timestamp or nonce.'})
        elif not verify_hmac(event, path, parsed_body_out=parsed_post_holder):
            return reply(401, {'error': 'Unauthorized: Request signature mismatch. Anti-cheat trigger.'})

    def _get_post_body():
        cached = parsed_post_holder.get('body')
        if isinstance(cached, dict):
            return cached
        return json.loads(event.get('body') or '{}', parse_float=Decimal)

    try:
        # Route: GET /auth/strava
        if path == '/auth/strava' and http_method == 'GET':
            params = event.get('queryStringParameters', {}) or {}
            code = params.get('code')
            error = params.get('error')
            state = params.get('state')

            if error:
                return reply(400, {'error': error})
            if not code:
                return reply(400, {'error': 'Missing code'})
            if not re.fullmatch(r'[A-Za-z0-9._-]{1,256}', code):
                return reply(400, {'error': 'Invalid code parameter'})
            if not state or not _verify_strava_state(state):
                return reply(400, {'error': 'Invalid or expired Strava OAuth state'})

            deep_link = (
                f"{_get_oauth_callback_origin()}/auth/strava/callback"
                f"?code={urllib.parse.quote(code, safe='')}"
                f"&state={urllib.parse.quote(state, safe='')}"
            )
            # Redirect to OS-verified HTTPS App / Universal Link
            html = f"""<!DOCTYPE html>
            <html>
            <head><title>Redirecting to RUNCYRA...</title></head>
            <body style="font-family:Arial, sans-serif; text-align:center; padding:50px; background:#f0f2f5;">
              <h2>Connecting to RUNCYRA...</h2>
              <p>Please wait while we redirect you to the application.</p>
              <script>
                window.location.replace({json.dumps(deep_link)});
              </script>
            </body>
            </html>"""
            return reply_html(200, html)

        # Route: POST /strava-state (Mint HMAC-signed Strava OAuth state bound to user_id)
        elif path == '/strava-state' and http_method == 'POST':
            body = _get_post_body()
            user_id = body.get('user_id')
            if not user_id:
                return reply(400, {'error': 'Missing user_id'})
            state, exp = _sign_strava_state(user_id)
            if not state:
                return reply(503, {'error': 'Session signing secret is not configured'})
            return reply(200, {'state': state, 'expires_at': exp})

        # Route: GET / POST /strava-token-exchange
        elif path == '/strava-token-exchange':
            if http_method == 'GET':
                # GET is when Strava redirects the user back to us
                params = event.get('queryStringParameters', {}) or {}
                code = params.get('code')
                state = params.get('state')

                if code and state:
                    bound_user_id = _verify_strava_state(state)
                    if not bound_user_id:
                        return reply(400, {'error': 'Invalid or expired Strava OAuth state'})
                    token_data = exchange_strava_code(code)
                    if token_data and 'access_token' in token_data:
                        athlete = token_data.get('athlete', {})
                        now_ts = int(time.time())
                        strava_expires_in = token_data.get('expires_in', 7 * 24 * 60 * 60)
                        item_payload = {
                            'state': state,
                            'user_id': bound_user_id,
                            'access_token': _encrypt_strava_token(token_data.get('access_token')),
                            'refresh_token': _encrypt_strava_token(token_data.get('refresh_token')),
                            'athlete_id': str(athlete.get('id', '')),
                            'athlete_name': f"{athlete.get('firstname', '')} {athlete.get('lastname', '')}".strip() or "Strava Athlete",
                            'expires_at': Decimal(str(now_ts + 600)),
                            'token_expires_at': Decimal(str(now_ts + strava_expires_in)),
                            'used': Decimal('0'),
                            'created_at': Decimal(str(now_ts))
                        }
                        strava_table.put_item(Item=item_payload)
                        table.put_item(
                            Item={
                                'user_id': f"strava_conn#{bound_user_id}",
                                'owner_user_id': bound_user_id,
                                'athlete_id': str(athlete.get('id', '')),
                                'access_token': _encrypt_strava_token(token_data.get('access_token')),
                                'refresh_token': _encrypt_strava_token(token_data.get('refresh_token')),
                                'token_expires_at': Decimal(str(now_ts + strava_expires_in)),
                                'updated_at': Decimal(str(now_ts)),
                            }
                        )
                    
                    # Return success HTML
                    html = """<!DOCTYPE html>
                    <html>
                    <head><title>Strava Connected</title></head>
                    <body style="font-family:Arial, sans-serif; text-align:center; padding:50px; background:#f0f2f5;">
                      <div style="background:white; padding:40px; border-radius:12px; max-width:400px; margin:0 auto; box-shadow:0 4px 15px rgba(0,0,0,0.08);">
                        <h2 style="color:#fc4c02; margin-bottom: 20px;">✓ Strava Authorization Complete!</h2>
                        <p style="color:#333; font-size:16px;">You can now close this window and return to RUNCYRA.</p>
                        <p style="color:#888; font-size:13px; margin-top:20px;">Your activities will sync automatically.</p>
                      </div>
                    </body>
                    </html>"""
                    return reply_html(200, html)
                return reply(400, {'error': 'Missing code or state in callback'})
                
            elif http_method == 'POST':
                # POST is when the authenticated mobile app claims the one-time token atomically by state
                body = _get_post_body()
                state_key = body.get('state')
                user_id = body.get('user_id')

                if not state_key or not user_id:
                    return reply(400, {'error': 'Missing state or user_id parameter'})

                bound_user_id = _verify_strava_state(state_key)
                if bound_user_id != user_id:
                    return reply(403, {'error': 'State does not belong to authenticated user'})

                now_dec = Decimal(str(int(time.time())))
                try:
                    upd_res = strava_table.update_item(
                        Key={'state': state_key},
                        UpdateExpression="SET #u = :one, claimed_by = :uid, claimed_at = :now REMOVE access_token, refresh_token",
                        ConditionExpression=(
                            "attribute_exists(#st) AND #u = :zero AND expires_at > :now "
                            "AND user_id = :uid"
                        ),
                        ExpressionAttributeNames={'#st': 'state', '#u': 'used'},
                        ExpressionAttributeValues={
                            ':zero': Decimal('0'),
                            ':one': Decimal('1'),
                            ':now': now_dec,
                            ':uid': user_id,
                        },
                        ReturnValues="ALL_OLD",
                    )
                except Exception as cond_err:
                    err_code = getattr(cond_err, 'response', {}).get('Error', {}).get('Code', '')
                    if err_code == 'ConditionalCheckFailedException' or 'ConditionalCheckFailed' in str(cond_err):
                        return reply(404, {'error': 'Authorization pending, expired, or not owned by user'})
                    raise

                item = upd_res.get('Attributes', {})
                return reply(200, {
                    'access_token': _decrypt_strava_token(item.get('access_token')),
                    'athlete_id': item.get('athlete_id'),
                    'athlete_name': item.get('athlete_name')
                })

        # Route: POST /login (Serverless OAuth2 Google / Apple Token Verification)
        elif path == '/login' and http_method == 'POST':
            body = _get_post_body()
            provider = str(body.get('provider') or 'google').strip().lower()

            if provider == 'apple':
                identity_token = body.get('identityToken') or body.get('idToken')
                if not identity_token:
                    return reply(400, {'error': 'Missing identityToken in payload'})

                allowed_apple_ids = {
                    cid.strip()
                    for cid in os.environ.get('APPLE_CLIENT_IDS', '').split(',')
                    if cid.strip()
                }
                if not allowed_apple_ids:
                    return reply(503, {'error': 'Apple OAuth audience verification is not configured'})

                try:
                    apple_claims = verify_apple_identity_token(identity_token, allowed_apple_ids)
                except Exception as apple_err:
                    print(f'Apple Token Verification failed: {apple_err}')
                    return reply(401, {'error': 'Invalid Apple Identity Token'})

                google_uid = apple_claims.get('sub')
                email = str(apple_claims.get('email') or '')
                name = str(body.get('displayName') or 'Apple Athlete')[:64]
                picture = ''
            else:
                id_token = body.get('idToken')
                if not isinstance(id_token, str) or not (0 < len(id_token) <= 4096):
                    return reply(400, {'error': 'Invalid idToken in payload'})

                # Enforce audience and email verification claims (fail closed)
                allowed_client_ids = {
                    cid.strip()
                    for cid in os.environ.get('GOOGLE_CLIENT_IDS', '').split(',')
                    if cid.strip()
                }
                if not allowed_client_ids:
                    return reply(503, {'error': 'Google OAuth audience verification is not configured'})

                try:
                    google_data = verify_google_identity_token(id_token, allowed_client_ids)
                except Exception:
                    print("Google Token Verification failed.")
                    return reply(401, {'error': 'Invalid Google ID Token'})

                # Extract user data directly from verified token
                google_uid = google_data.get('sub')
                email = google_data.get('email', '')
                name = google_data.get('name', 'Google Athlete')
                picture = google_data.get('picture', '')

            if not SESSION_SECRET:
                return reply(503, {'error': 'Session signing secret is not configured'})

            if not google_uid:
                return reply(400, {'error': 'Failed to retrieve verified user ID from token'})

            login_nonce = parsed_post_holder.get('nonce')
            if not login_nonce or not _consume_request_nonce(login_nonce):
                return reply(401, {'error': 'Unauthorized: Replayed or missing login nonce.'})

            now_ts = int(time.time())
            expires_at = now_ts + 86400
            session_nonce = secrets.token_hex(16)

            # Check if profile already exists in DynamoDB without fetching backup_payload
            db_res = table.get_item(
                Key={'user_id': google_uid},
                ProjectionExpression=(
                    "user_id, email, display_name, photo_url, is_pro, tier, "
                    "career_level, xp, fans, prestige, #s, focus_event, "
                    "weekly_accumulated_km, morale, energy, updated_at"
                ),
                ExpressionAttributeNames={'#s': 'season'},
            )
            profile_item = db_res.get('Item')

            if not profile_item:
                # First time login: Create new profile in DynamoDB (defaulting to season=1 for leaderboard indexing)
                profile_item = {
                    'user_id': google_uid,
                    'email': email,
                    'display_name': name,
                    'photo_url': picture,
                    'is_pro': Decimal('0'),
                    'tier': Decimal('0'), # 0 = free, 1 = plus, 2 = pro
                    'career_level': Decimal('1'),
                    'xp': Decimal('0'),
                    'morale': Decimal('100'),
                    'energy': Decimal('100'),
                    'fans': Decimal('0'),
                    'prestige': Decimal('1'),
                    'season': Decimal('1'), # For leaderboard partition key GSI
                    'weekly_accumulated_km': Decimal('0.0'),
                    'session_nonce': session_nonce,
                    'session_expires_at': Decimal(str(expires_at)),
                    'updated_at': Decimal(str(now_ts))
                }
                table.put_item(Item=profile_item)
            else:
                # Update basic info, per-session nonce, and active session expiry timestamp
                table.update_item(
                    Key={'user_id': google_uid},
                    UpdateExpression=(
                        "SET display_name = :name, photo_url = :pic, "
                        "session_nonce = :nonce, session_expires_at = :exp, updated_at = :updated"
                    ),
                    ExpressionAttributeValues={
                        ':name': name,
                        ':pic': picture,
                        ':nonce': session_nonce,
                        ':exp': Decimal(str(expires_at)),
                        ':updated': Decimal(str(now_ts))
                    }
                )

            # Cache rotated session nonce in Redis for fast subsequent HMAC verification
            _write_session_cache(google_uid, session_nonce, expires_at)

            # Derive nonced per-session dynamic HMAC key securely
            h_der = hmac.new(SESSION_SECRET, f"{google_uid}:{session_nonce}".encode('utf-8'), hashlib.sha256)
            session_key = h_der.hexdigest()

            return reply(200, {
                'status': 'login_success',
                'user_id': google_uid,
                'email': email,
                'display_name': name,
                'photo_url': picture,
                'is_pro': int(profile_item.get('is_pro', 0)) == 1,
                'tier': int(profile_item.get('tier', 0)),
                'session_key': session_key,
                'expires_at': expires_at,
            })

        # Route: POST /logout (Server-side session revocation)
        elif path == '/logout' and http_method == 'POST':
            body = _get_post_body()
            user_id = body.get('user_id')
            if not user_id:
                return reply(400, {'error': 'Missing user_id'})
            table.update_item(
                Key={'user_id': user_id},
                UpdateExpression="SET session_expires_at = :revoked, updated_at = :updated REMOVE session_nonce",
                ExpressionAttributeValues={
                    ':revoked': Decimal('0'),
                    ':updated': Decimal(str(int(time.time()))),
                },
            )
            _invalidate_session_cache(user_id)
            return reply(200, {'status': 'logout_success'})

        # Route: POST /sync
        elif path == '/sync' and http_method == 'POST':
            body = _get_post_body()
            user_id = body.get('user_id')
            if not user_id:
                return reply(400, {'error': 'Missing user_id in payload'})

            # Never allow client sync payloads to overwrite authoritative `is_pro`, `tier`,
            # or progression metrics (`fans`, `prestige`, `career_level`, `xp`, `weekly_accumulated_km`)
            update_expression = "SET display_name = :display_name, focus_event = :focus_event, " \
                                "morale = :morale, energy = :energy, #s = :season, updated_at = :updated"

            expression_values = {
                ':display_name': str(body.get('display_name', 'Anonymous Runner'))[:64],
                ':focus_event': str(body.get('focus_event', '100m'))[:32],
                ':morale': _clamp_decimal(body.get('morale', 100.0), 0, 100, 100),
                ':energy': _clamp_decimal(body.get('energy', 100.0), 0, 100, 100),
                ':season': _clamp_decimal(body.get('season', 1), 1, 1000, 1),
                ':updated': Decimal(str(int(time.time())))
            }

            table.update_item(
                Key={'user_id': user_id},
                UpdateExpression=update_expression,
                ExpressionAttributeNames={'#s': 'season'},
                ExpressionAttributeValues=expression_values
            )

            return reply(200, {'status': 'sync_success', 'user_id': user_id})

        # Route: POST /backup (Compressed snapshot in S3 with DynamoDB metadata pointer)
        elif path == '/backup' and http_method == 'POST':
            body = _get_post_body()
            user_id = body.get('user_id')
            backup_payload = body.get('payload')
            raw_hash = body.get('payload_hash')
            payload_hash = (
                raw_hash.strip()
                if isinstance(raw_hash, str) and 0 < len(raw_hash.strip()) <= 128
                else None
            )

            if not user_id or backup_payload is None:
                return reply(400, {'error': 'Missing user_id or payload'})

            updated_at_ts = int(time.time())
            # Write compressed snapshot to S3 BEFORE updating the DynamoDB pointer
            # so a failed S3 upload never leaves a dangling pointer.
            s3_key = _write_backup_to_s3(
                user_id,
                backup_payload,
                payload_hash,
                updated_at_ts,
            )
            if s3_key:
                if payload_hash:
                    update_resp = table.update_item(
                        Key={'user_id': user_id},
                        UpdateExpression="SET backup_s3_key = :s3_key, backup_hash = :hash, updated_at = :updated REMOVE backup_payload",
                        ExpressionAttributeValues={
                            ':s3_key': s3_key,
                            ':hash': payload_hash,
                            ':updated': Decimal(str(updated_at_ts)),
                        },
                        ReturnValues='ALL_OLD',
                    )
                else:
                    update_resp = table.update_item(
                        Key={'user_id': user_id},
                        UpdateExpression="SET backup_s3_key = :s3_key, updated_at = :updated REMOVE backup_payload",
                        ExpressionAttributeValues={
                            ':s3_key': s3_key,
                            ':updated': Decimal(str(updated_at_ts)),
                        },
                        ReturnValues='ALL_OLD',
                    )
                old_key = ((update_resp or {}).get('Attributes') or {}).get('backup_s3_key')
                _prune_superseded_backup_key(user_id, old_key, s3_key)
            elif payload_hash:
                table.update_item(
                    Key={'user_id': user_id},
                    UpdateExpression="SET backup_payload = :payload, backup_hash = :hash, updated_at = :updated",
                    ExpressionAttributeValues={
                        ':payload': backup_payload,
                        ':hash': payload_hash,
                        ':updated': Decimal(str(updated_at_ts)),
                    },
                )
            else:
                table.update_item(
                    Key={'user_id': user_id},
                    UpdateExpression="SET backup_payload = :payload, updated_at = :updated",
                    ExpressionAttributeValues={
                        ':payload': backup_payload,
                        ':updated': Decimal(str(updated_at_ts)),
                    },
                )
            resp_body = {'status': 'backup_success', 'updated_at': updated_at_ts}
            if payload_hash:
                resp_body['payload_hash'] = payload_hash
            return reply(200, resp_body)

        # Route: GET /backup (Restore user profile or metadata-only freshness check)
        elif path == '/backup' and http_method == 'GET':
            params = event.get('queryStringParameters', {}) or {}
            user_id = params.get('user_id')
            meta_only = str(params.get('meta_only') or '').strip().lower() in ('1', 'true')

            if not user_id:
                return reply(400, {'error': 'Missing user_id parameter'})

            # A restore hands back everything the athlete has ever logged —
            # meals, glucose readings, hydration, GPS routes. It has to prove
            # who is asking, which the POST-only signature check never did.
            if not verify_hmac_query(event, path):
                return reply(401, {'error': 'Unauthorized: read signature mismatch.'})

            if meta_only:
                db_res = table.get_item(
                    Key={'user_id': user_id},
                    ProjectionExpression='updated_at, backup_hash',
                )
                item = db_res.get('Item', {})
                updated_at = item.get('updated_at')
                return reply(200, {
                    'status': 'meta_success',
                    'user_id': user_id,
                    'updated_at': int(updated_at) if updated_at is not None else None,
                    'payload_hash': item.get('backup_hash'),
                })

            db_res = table.get_item(
                Key={'user_id': user_id},
                ProjectionExpression='backup_s3_key, backup_payload, updated_at, backup_hash',
            )
            item = db_res.get('Item', {})
            s3_key = item.get('backup_s3_key')
            backup_payload = item.get('backup_payload', {})
            if s3_key:
                try:
                    resolved = _read_backup_from_s3(user_id, s3_key)
                    if resolved is not None:
                        backup_payload = resolved
                except ValueError:
                    return reply(500, {'error': 'Invalid backup pointer'})
                except ClientError as s3_err:
                    err_code = str((s3_err.response or {}).get('Error', {}).get('Code', ''))
                    if err_code in ('NoSuchKey', '404') and 'backup_payload' in item:
                        backup_payload = item.get('backup_payload', {})
                    else:
                        print(f"Failed to read S3 backup for {user_id}: {s3_err}")
                        return reply(500, {'error': 'Failed to read cloud backup'})
            updated_at = item.get('updated_at')

            return reply(200, {
                'status': 'restore_success',
                'user_id': user_id,
                'updated_at': int(updated_at) if updated_at is not None else None,
                'payload_hash': item.get('backup_hash'),
                'payload': backup_payload
            })

        # Route: DELETE /backup (Permanent account and backup erasure - GDPR Art. 17)
        elif path == '/backup' and http_method == 'DELETE':
            params = event.get('queryStringParameters', {}) or {}
            user_id = params.get('user_id')

            if not user_id:
                try:
                    body = json.loads(event.get('body', '{}'))
                    user_id = body.get('user_id')
                except Exception:
                    pass

            if not user_id:
                return reply(400, {'error': 'Missing user_id parameter'})

            if not verify_hmac_query(event, path):
                return reply(401, {'error': 'Unauthorized: delete signature mismatch.'})

            try:
                table.delete_item(Key={'user_id': user_id})

                # Also batch-delete all owned telemetry/daily-quota items indexed via OwnerUserIndex
                owned_keys = []
                query_kwargs = {
                    'IndexName': 'OwnerUserIndex',
                    'KeyConditionExpression': Key('owner_user_id').eq(user_id),
                }
                while True:
                    owned_res = table.query(**query_kwargs)
                    for row in owned_res.get('Items', []):
                        if row.get('user_id'):
                            owned_keys.append(row['user_id'])
                    last_key = owned_res.get('LastEvaluatedKey')
                    if not last_key:
                        break
                    query_kwargs['ExclusiveStartKey'] = last_key

                if owned_keys:
                    with table.batch_writer() as batch:
                        for item_pk in owned_keys:
                            batch.delete_item(Key={'user_id': item_pk})

                # Erase all Strava OAuth auth code rows bound to user_id (GDPR Art. 17)
                strava_states = []
                strava_query_kwargs = {
                    'IndexName': 'UserIdIndex',
                    'KeyConditionExpression': Key('user_id').eq(user_id),
                }
                while True:
                    strava_res = strava_table.query(**strava_query_kwargs)
                    for srow in strava_res.get('Items', []):
                        if srow.get('state'):
                            strava_states.append(srow['state'])
                    s_last = strava_res.get('LastEvaluatedKey')
                    if not s_last:
                        break
                    strava_query_kwargs['ExclusiveStartKey'] = s_last

                if strava_states:
                    with strava_table.batch_writer() as sbatch:
                        for st_pk in strava_states:
                            sbatch.delete_item(Key={'state': st_pk})

                # Erase all compressed S3 backup snapshots for this user (GDPR Art. 17)
                _delete_user_backups_from_s3(user_id)

                _invalidate_session_cache(user_id)
                if redis_client:
                    try:
                        redis_client.delete(f'runcyra_user_{user_id}')
                    except Exception:
                        pass
                return reply(200, {
                    'status': 'delete_success',
                    'message': f'Profile and backup for {user_id} permanently erased.'
                })
            except Exception as del_err:
                print(f"Failed to delete profile for {user_id}: {del_err}")
                return reply(500, {'error': 'Failed to delete user profile'})

        # Route: POST /telemetry
        elif path == '/telemetry' and http_method == 'POST':
            body = _get_post_body()
            user_id = body.get('user_id')
            session_id = str(body.get('session_id') or '').strip()

            if not user_id or not session_id or len(session_id) > 128:
                return reply(400, {'error': 'Missing or invalid user_id or session_id'})

            raw_strava_activity_id = body.get('strava_activity_id')
            strava_activity_id = (
                str(raw_strava_activity_id).strip()
                if raw_strava_activity_id is not None
                else ''
            )
            now_ts = int(time.time())

            # Local-only telemetry (without verified Strava activity) never awards ranked rewards
            if not strava_activity_id:
                max_speed = float(body.get('max_speed', 0.0))
                avg_hr = float(body.get('avg_hr', 0.0))
                distance = Decimal(str(body.get('distance', 0.0)))
                duration_raw = (
                    body.get('duration_seconds')
                    if body.get('duration_seconds') is not None
                    else body.get('duration')
                )
                if duration_raw is None:
                    return reply(400, {'error': 'Missing or invalid duration_seconds'})
                try:
                    duration_sec = float(duration_raw)
                except (TypeError, ValueError):
                    return reply(400, {'error': 'Missing or invalid duration_seconds'})
                if duration_sec <= 0:
                    return reply(400, {'error': 'Missing or invalid duration_seconds'})
                implied_speed = float(distance) / (duration_sec / 3600.0)

                is_valid = True
                message = 'Local telemetry recorded without ranked leaderboard rewards; verified Strava activity required.'
                if (
                    max_speed > 45.0
                    or implied_speed > 45.0
                    or (implied_speed > 28.0 and duration_sec > 120)
                    or distance > Decimal('100')
                ):
                    is_valid = False
                    message = 'Anti-Cheat Flag: Unrealistic speed or distance exceeding 100 km detected.'
                elif avg_hr > 0 and avg_hr < 45.0:
                    message += ' Warning: Abnormally low heart rate detected for high speed.'

                dedup_user_key = f"telemetry#{user_id}#{session_id}"
                try:
                    table.put_item(
                        Item={
                            'user_id': dedup_user_key,
                            'session_id': session_id,
                            'owner_user_id': user_id,
                            'ttl': Decimal(str(now_ts + 30 * 86400)),
                            'created_at': Decimal(str(now_ts)),
                        },
                        ConditionExpression="attribute_not_exists(user_id)",
                    )
                except Exception as dedup_err:
                    err_code = getattr(dedup_err, 'response', {}).get('Error', {}).get('Code', '')
                    if err_code == 'ConditionalCheckFailedException' or 'ConditionalCheckFailed' in str(dedup_err):
                        return reply(200, {
                            'status': 'duplicate',
                            'session_id': session_id,
                            'isValid': is_valid,
                            'awarded': False,
                            'ranked': False,
                            'message': 'Telemetry session already processed.',
                        })
                    raise

                return reply(200, {
                    'status': 'local_unverified' if is_valid else 'flagged',
                    'session_id': session_id,
                    'isValid': is_valid,
                    'awarded': False,
                    'ranked': False,
                    'message': message,
                })

            if not re.fullmatch(r'[0-9]{1,20}', strava_activity_id) or int(strava_activity_id) <= 0:
                return reply(400, {'error': 'Invalid strava_activity_id'})

            dedup_strava_key = f"telemetry_strava#{user_id}#{strava_activity_id}"
            utc_day = time.strftime('%Y-%m-%d', time.gmtime(now_ts))
            daily_quota_key = f"telemetry_daily#{user_id}#{utc_day}"
            conn_key = f"strava_conn#{user_id}"

            # Single BatchGetItem pre-check BEFORE calling Strava so duplicates, disconnected
            # athletes, and exhausted daily quotas incur 0 outbound Strava HTTP calls.
            conn_item = {}
            dedup_item = None
            quota_item = None
            if callable(getattr(dynamodb, 'batch_get_item', None)):
                batch_resp = dynamodb.batch_get_item(
                    RequestItems={
                        TABLE_NAME: {
                            'Keys': [
                                {'user_id': conn_key},
                                {'user_id': dedup_strava_key},
                                {'user_id': daily_quota_key},
                            ]
                        }
                    }
                )
                for row in (batch_resp.get('Responses') or {}).get(TABLE_NAME, []):
                    row_uid = row.get('user_id')
                    if row_uid == conn_key:
                        conn_item = row
                    elif row_uid == dedup_strava_key:
                        dedup_item = row
                    elif row_uid == daily_quota_key:
                        quota_item = row
            else:
                conn_item = (table.get_item(Key={'user_id': conn_key}).get('Item') or {})
                dedup_item = table.get_item(Key={'user_id': dedup_strava_key}).get('Item')
                quota_item = table.get_item(Key={'user_id': daily_quota_key}).get('Item')

            if dedup_item is not None:
                return reply(200, {
                    'status': 'duplicate',
                    'session_id': session_id,
                    'strava_activity_id': strava_activity_id,
                    'isValid': True,
                    'awarded': False,
                    'ranked': False,
                    'message': 'Strava activity already awarded ranked telemetry.',
                })

            enc_access = conn_item.get('access_token')
            enc_refresh = conn_item.get('refresh_token')
            expected_athlete_id = str(conn_item.get('athlete_id') or '').strip()
            if not enc_access or not expected_athlete_id:
                return reply(403, {'error': 'Strava connection required for ranked leaderboard telemetry.'})

            if quota_item is not None:
                current_count = Decimal(str(quota_item.get('daily_count') or 0))
                current_km = Decimal(str(quota_item.get('daily_km') or 0))
                if current_count >= Decimal('6') or current_km >= Decimal('100'):
                    return reply(429, {
                        'error': 'Daily telemetry quota exceeded (max 6 runs / 100 km per UTC day).'
                    })

            access_token = _decrypt_strava_token(enc_access)
            refresh_token = _decrypt_strava_token(enc_refresh) if enc_refresh else ''
            expires_at = int(conn_item.get('token_expires_at') or 0)
            if expires_at <= now_ts and refresh_token:
                refresh_timeout = _remaining_strava_timeout(context, max_timeout=4.0)
                if refresh_timeout is None:
                    return reply(504, {'error': 'Upstream Strava verification timed out'})
                refreshed = _refresh_strava_access_token(refresh_token, refresh_timeout)
                if not refreshed or 'access_token' not in refreshed:
                    return reply(401, {'error': 'Failed to refresh Strava OAuth token'})
                access_token = refreshed['access_token']
                refresh_token = refreshed.get('refresh_token') or refresh_token
                new_exp = now_ts + int(refreshed.get('expires_in', 21600))
                table.put_item(
                    Item={
                        **conn_item,
                        'access_token': _encrypt_strava_token(access_token),
                        'refresh_token': _encrypt_strava_token(refresh_token),
                        'token_expires_at': Decimal(str(new_exp)),
                        'updated_at': Decimal(str(now_ts)),
                    }
                )

            fetch_timeout = _remaining_strava_timeout(context, max_timeout=4.0)
            if fetch_timeout is None:
                return reply(504, {'error': 'Upstream Strava verification timed out'})
            status_code, activity = _fetch_strava_activity(
                access_token, strava_activity_id, fetch_timeout
            )
            if status_code == 401 and refresh_token:
                retry_refresh_timeout = _remaining_strava_timeout(context, max_timeout=4.0)
                if retry_refresh_timeout is None:
                    return reply(504, {'error': 'Upstream Strava verification timed out'})
                refreshed = _refresh_strava_access_token(refresh_token, retry_refresh_timeout)
                if refreshed and 'access_token' in refreshed:
                    access_token = refreshed['access_token']
                    refresh_token = refreshed.get('refresh_token') or refresh_token
                    new_exp = now_ts + int(refreshed.get('expires_in', 21600))
                    table.put_item(
                        Item={
                            **conn_item,
                            'access_token': _encrypt_strava_token(access_token),
                            'refresh_token': _encrypt_strava_token(refresh_token),
                            'token_expires_at': Decimal(str(new_exp)),
                            'updated_at': Decimal(str(now_ts)),
                        }
                    )
                    retry_fetch_timeout = _remaining_strava_timeout(context, max_timeout=4.0)
                    if retry_fetch_timeout is None:
                        return reply(504, {'error': 'Upstream Strava verification timed out'})
                    status_code, activity = _fetch_strava_activity(
                        access_token, strava_activity_id, retry_fetch_timeout
                    )

            if status_code != 200 or not isinstance(activity, dict):
                return reply(502 if status_code >= 500 else 400, {'error': 'Unable to verify Strava activity'})

            activity_athlete_id = str((activity.get('athlete') or {}).get('id', '')).strip()
            if activity_athlete_id != expected_athlete_id:
                return reply(403, {'error': 'Strava activity does not belong to authenticated athlete'})

            if activity.get('manual') is True:
                return reply(200, {
                    'status': 'rejected_manual',
                    'session_id': session_id,
                    'strava_activity_id': strava_activity_id,
                    'isValid': False,
                    'awarded': False,
                    'ranked': False,
                    'message': 'Manual Strava activities are ineligible for ranked leaderboard rewards.',
                })

            sport_type = str(activity.get('sport_type') or activity.get('type') or '').strip()
            if sport_type not in {'Run', 'TrailRun', 'VirtualRun', 'Track'}:
                return reply(200, {
                    'status': 'rejected_sport_type',
                    'session_id': session_id,
                    'strava_activity_id': strava_activity_id,
                    'isValid': False,
                    'awarded': False,
                    'ranked': False,
                    'message': 'Only running Strava activities qualify for ranked leaderboard rewards.',
                })

            distance = (Decimal(str(activity.get('distance') or 0)) / Decimal('1000')).quantize(Decimal('0.001'))
            duration_sec = float(activity.get('moving_time') or activity.get('elapsed_time') or 0)
            if duration_sec <= 0 or distance <= Decimal('0'):
                return reply(400, {'error': 'Verified Strava activity has non-positive distance or moving time'})

            implied_speed = float(distance) / (duration_sec / 3600.0)
            if implied_speed > 45.0 or (implied_speed > 28.0 and duration_sec > 120) or distance > Decimal('100'):
                return reply(200, {
                    'status': 'flagged',
                    'session_id': session_id,
                    'strava_activity_id': strava_activity_id,
                    'isValid': False,
                    'awarded': False,
                    'ranked': False,
                    'message': 'Anti-Cheat Flag: Unrealistic speed or distance exceeding 100 km detected.',
                })

            earned_xp = Decimal(min(int(distance * 50), 5000))
            earned_fans = Decimal(min(int(distance * 10), 1000))
            meta_client = getattr(getattr(dynamodb, 'meta', None), 'client', None)
            if callable(getattr(meta_client, 'transact_write_items', None)):
                try:
                    meta_client.transact_write_items(
                        TransactItems=[
                            {
                                'Put': {
                                    'TableName': TABLE_NAME,
                                    'Item': _serialize_ddb_item({
                                        'user_id': dedup_strava_key,
                                        'strava_activity_id': strava_activity_id,
                                        'session_id': session_id,
                                        'owner_user_id': user_id,
                                        'ttl': Decimal(str(now_ts + 90 * 86400)),
                                        'created_at': Decimal(str(now_ts)),
                                    }),
                                    'ConditionExpression': 'attribute_not_exists(user_id)',
                                }
                            },
                            {
                                'Update': {
                                    'TableName': TABLE_NAME,
                                    'Key': _serialize_ddb_item({'user_id': daily_quota_key}),
                                    'UpdateExpression': (
                                        'ADD daily_count :one, daily_km :dist '
                                        'SET owner_user_id = :owner, #ttl = :ttl, updated_at = :now'
                                    ),
                                    'ConditionExpression': (
                                        '(attribute_not_exists(daily_count) OR daily_count < :max_runs) '
                                        'AND (attribute_not_exists(daily_km) OR daily_km <= :max_km_before)'
                                    ),
                                    'ExpressionAttributeNames': {'#ttl': 'ttl'},
                                    'ExpressionAttributeValues': _serialize_ddb_item({
                                        ':one': Decimal('1'),
                                        ':dist': distance,
                                        ':max_runs': Decimal('6'),
                                        ':max_km_before': Decimal('100') - distance,
                                        ':owner': user_id,
                                        ':ttl': Decimal(str(now_ts + 7 * 86400)),
                                        ':now': Decimal(str(now_ts)),
                                    }),
                                }
                            },
                            {
                                'Update': {
                                    'TableName': TABLE_NAME,
                                    'Key': _serialize_ddb_item({'user_id': user_id}),
                                    'UpdateExpression': (
                                        'ADD weekly_accumulated_km :dist, xp :xp, fans :fans '
                                        'SET updated_at = :updated'
                                    ),
                                    'ExpressionAttributeValues': _serialize_ddb_item({
                                        ':dist': distance,
                                        ':xp': earned_xp,
                                        ':fans': earned_fans,
                                        ':updated': Decimal(str(now_ts)),
                                    }),
                                }
                            },
                        ]
                    )
                    awarded = True
                except Exception as tx_err:
                    tx_resp = getattr(tx_err, 'response', {}) or {}
                    tx_code = tx_resp.get('Error', {}).get('Code', '')
                    reasons = tx_resp.get('CancellationReasons') or []
                    if tx_code == 'TransactionCanceledException':
                        if len(reasons) > 0 and reasons[0].get('Code') == 'ConditionalCheckFailed':
                            return reply(200, {
                                'status': 'duplicate',
                                'session_id': session_id,
                                'strava_activity_id': strava_activity_id,
                                'isValid': True,
                                'awarded': False,
                                'ranked': False,
                                'message': 'Strava activity already awarded ranked telemetry.',
                            })
                        if len(reasons) > 1 and reasons[1].get('Code') == 'ConditionalCheckFailed':
                            return reply(429, {
                                'error': 'Daily telemetry quota exceeded (max 6 runs / 100 km per UTC day).'
                            })
                    raise
            else:
                try:
                    table.put_item(
                        Item={
                            'user_id': dedup_strava_key,
                            'strava_activity_id': strava_activity_id,
                            'session_id': session_id,
                            'owner_user_id': user_id,
                            'ttl': Decimal(str(now_ts + 90 * 86400)),
                            'created_at': Decimal(str(now_ts)),
                        },
                        ConditionExpression="attribute_not_exists(user_id)",
                    )
                except Exception as dedup_err:
                    err_code = getattr(dedup_err, 'response', {}).get('Error', {}).get('Code', '')
                    if err_code == 'ConditionalCheckFailedException' or 'ConditionalCheckFailed' in str(dedup_err):
                        return reply(200, {
                            'status': 'duplicate',
                            'session_id': session_id,
                            'strava_activity_id': strava_activity_id,
                            'isValid': True,
                            'awarded': False,
                            'ranked': False,
                            'message': 'Strava activity already awarded ranked telemetry.',
                        })
                    raise
                try:
                    table.update_item(
                        Key={'user_id': daily_quota_key},
                        UpdateExpression="ADD daily_count :one, daily_km :dist SET owner_user_id = :owner, #ttl = :ttl, updated_at = :now",
                        ConditionExpression=(
                            "(attribute_not_exists(daily_count) OR daily_count < :max_runs) "
                            "AND (attribute_not_exists(daily_km) OR daily_km <= :max_km_before)"
                        ),
                        ExpressionAttributeNames={'#ttl': 'ttl'},
                        ExpressionAttributeValues={
                            ':one': Decimal('1'),
                            ':dist': distance,
                            ':max_runs': Decimal('6'),
                            ':max_km_before': Decimal('100') - distance,
                            ':owner': user_id,
                            ':ttl': Decimal(str(now_ts + 7 * 86400)),
                            ':now': Decimal(str(now_ts)),
                        },
                    )
                except Exception as quota_err:
                    err_code = getattr(quota_err, 'response', {}).get('Error', {}).get('Code', '')
                    if err_code == 'ConditionalCheckFailedException' or 'ConditionalCheckFailed' in str(quota_err):
                        return reply(429, {
                            'error': 'Daily telemetry quota exceeded (max 6 runs / 100 km per UTC day).'
                        })
                    raise
                table.update_item(
                    Key={'user_id': user_id},
                    UpdateExpression="ADD weekly_accumulated_km :dist, xp :xp, fans :fans SET updated_at = :updated",
                    ExpressionAttributeValues={
                        ':dist': distance,
                        ':xp': earned_xp,
                        ':fans': earned_fans,
                        ':updated': Decimal(str(now_ts)),
                    },
                )
                awarded = True

            return reply(200, {
                'status': 'verified',
                'session_id': session_id,
                'strava_activity_id': strava_activity_id,
                'isValid': True,
                'awarded': awarded,
                'ranked': awarded,
                'message': 'Strava activity verified and ranked rewards awarded.',
            })

        # Route: GET /leaderboard or POST /leaderboard
        elif path == '/leaderboard':
            if http_method == 'GET':
                if not verify_hmac_query(event, path):
                    return reply(401, {'error': 'Unauthorized'})

                # HIGH PERFORMANCE UPGRADE: Retrieve from Redis first!
                cached_leaderboard = None
                if redis_client:
                    try:
                        cached_data = redis_client.get('runcyra_leaderboard_v2')
                        if cached_data:
                            cached_leaderboard = json.loads(cached_data)
                            print("Redis Cache Hit: Retrieved global leaderboard.")
                    except Exception as cache_err:
                        print(f"Redis cache read failed: {cache_err}")

                if cached_leaderboard is not None:
                    return reply(200, {'leaderboard': cached_leaderboard})

                # HIGH PERFORMANCE UPGRADE: Query GSI LeaderboardIndex instead of Scanning!
                # season=1 sorted by fans descending, Limit=10 (fail closed on GSI failure)
                try:
                    response = table.query(
                        IndexName='LeaderboardIndex',
                        KeyConditionExpression=Key('season').eq(1),
                        ScanIndexForward=False, # Sort descending (highest fans first)
                        Limit=10,
                        ProjectionExpression="user_id, display_name, prestige, fans, career_level",
                    )
                    items = response.get('Items', [])
                except Exception as query_err:
                    print(f"GSI LeaderboardIndex query failed: {type(query_err).__name__}")
                    return reply(503, {'error': 'Leaderboard temporarily unavailable'})

                leaderboard = []
                for index, item in enumerate(items):
                    leaderboard.append({
                        'rank': index + 1,
                        'user_ref': public_user_ref(item.get('user_id')),
                        'display_name': f"Athlete #{index + 1}",
                        'prestige': int(item.get('prestige', 1)),
                        'fans': int(item.get('fans', 0)),
                        'career_level': int(item.get('career_level', 1)),
                    })
                
                # Cache list in Redis for 300 seconds
                if redis_client:
                    try:
                        redis_client.setex(
                            'runcyra_leaderboard_v2',
                            300,
                            json.dumps(leaderboard, cls=DecimalEncoder)
                        )
                        print("Redis Cache Seeded successfully.")
                    except Exception as cache_err:
                        print(f"Redis cache write failed: {cache_err}")

                return reply(200, {'leaderboard': leaderboard})

            elif http_method == 'POST':
                return reply(403, {'error': 'Leaderboard scores are server-authoritative and derived from verified telemetry.'})

        # Route: POST /webhooks/revenuecat
        elif path == '/webhooks/revenuecat' and http_method == 'POST':
            # Webhook authentication (fail closed if secret is unset)
            auth_header = headers.get('authorization') or headers.get('Authorization')
            expected_token = _get_runtime_secret('REVENUECAT_API_KEY')
            if not expected_token:
                print("RevenueCat Webhook Failed: REVENUECAT_API_KEY not configured.")
                return reply(500, {'error': 'Webhook secret not configured'})

            provided_token = (
                auth_header[7:].strip()
                if auth_header and auth_header.startswith('Bearer ')
                else (auth_header or '').strip()
            )
            if not provided_token or not hmac.compare_digest(provided_token, expected_token):
                print("RevenueCat Webhook Failed: Unauthorized access token.")
                return reply(401, {'error': 'Unauthorized webhook call'})

            body = json.loads(event.get('body', '{}'))
            rc_event = body.get('event', {})
            if not isinstance(rc_event, dict):
                return reply(400, {'error': 'Malformed RevenueCat event payload'})

            rc_env = str(rc_event.get('environment') or '').strip().upper()
            runtime_env = (
                os.environ.get('ENVIRONMENT') or os.environ.get('NODE_ENV') or 'prod'
            ).strip().lower()
            is_local_dev = runtime_env in ('local', 'dev', 'development', 'test')
            allow_sandbox = (
                is_local_dev
                and os.environ.get('ALLOW_REVENUECAT_SANDBOX', '').strip().lower() == 'true'
            )
            if rc_env != 'PRODUCTION' and not (allow_sandbox and rc_env == 'SANDBOX'):
                return reply(200, {'status': 'ignored', 'reason': 'non_production_environment'})

            event_type = str(rc_event.get('type') or '').strip().upper()
            user_id = str(rc_event.get('app_user_id') or '').strip()
            raw_entitlement_ids = rc_event.get('entitlement_ids')
            entitlement_ids = (
                [str(item).strip().lower() for item in raw_entitlement_ids if str(item).strip()]
                if isinstance(raw_entitlement_ids, list)
                else []
            )
            entitlement_id = str(rc_event.get('entitlement_id') or '').strip().lower()
            product_id = str(rc_event.get('product_id') or '').strip().lower()
            event_id = str(rc_event.get('id') or '').strip()
            try:
                event_ts = int(rc_event.get('event_timestamp_ms') or 0)
            except (TypeError, ValueError):
                event_ts = 0

            print(f"RevenueCat Webhook Event: {event_type} Env={rc_env}")

            if not user_id or not event_type or not event_id or event_ts <= 0:
                return reply(400, {'error': 'Missing event id, type, app_user_id, or event_timestamp_ms'})

            # Map explicit active/terminal lifecycle events in parity with Node webhookController
            # (SubscriptionTier enum: free=0, plus=1, pro=2, elite=3)
            active_events = {
                'INITIAL_PURCHASE',
                'RENEWAL',
                'UNCANCELLATION',
                'PRODUCT_CHANGE',
                'NON_RENEWING_PURCHASE',
            }
            terminal_events = {'EXPIRATION', 'BILLING_ISSUE', 'SUBSCRIPTION_PAUSED'}
            if event_type in active_events:
                if not entitlement_id and not entitlement_ids and not product_id:
                    return reply(400, {'error': 'Missing entitlement_id for active purchase event'})
                is_elite = (
                    any('elite' in e for e in entitlement_ids)
                    or 'elite' in entitlement_id
                    or 'elite' in product_id
                )
                is_pro_ent = (
                    any('pro' in e for e in entitlement_ids)
                    or 'pro' in entitlement_id
                    or 'pro' in product_id
                )
                is_plus = (
                    any('plus' in e for e in entitlement_ids)
                    or 'plus' in entitlement_id
                    or 'plus' in product_id
                )
                if is_elite:
                    tier_index = 3
                    is_pro = 1
                elif is_pro_ent:
                    tier_index = 2
                    is_pro = 1
                elif is_plus:
                    tier_index = 1
                    is_pro = 0
                else:
                    return reply(200, {'status': 'ignored', 'reason': 'unhandled_entitlement'})
            elif event_type in terminal_events:
                tier_index = 0
                is_pro = 0
            else:
                return reply(200, {'status': 'ignored', 'reason': 'unhandled_event_type'})

            # Write new subscription tier with replay & out-of-order guard to DynamoDB profile
            try:
                table.update_item(
                    Key={'user_id': user_id},
                    UpdateExpression=(
                        "SET is_pro = :is_pro, tier = :tier, "
                        "last_rc_event_id = :eid, last_rc_event_ts = :ets, updated_at = :updated"
                    ),
                    ConditionExpression=(
                        "(attribute_not_exists(last_rc_event_id) OR last_rc_event_id <> :eid) "
                        "AND (attribute_not_exists(last_rc_event_ts) OR last_rc_event_ts <= :ets)"
                    ),
                    ExpressionAttributeValues={
                        ':is_pro': Decimal(str(is_pro)),
                        ':tier': Decimal(str(tier_index)),
                        ':eid': event_id,
                        ':ets': Decimal(str(event_ts)),
                        ':updated': Decimal(str(int(time.time()))),
                    },
                )
                print(f"Successfully updated User={user_id} tier to {tier_index} (is_pro={is_pro}) via S2S Webhook.")

                return reply(200, {'status': 'webhook_processed', 'tier': tier_index})
            except ClientError as db_err:
                if db_err.response.get('Error', {}).get('Code') == 'ConditionalCheckFailedException':
                    return reply(200, {'status': 'ignored', 'reason': 'duplicate_or_stale_event'})
                print(f"DynamoDB Webhook Update failed: {db_err}")
                return reply(500, {'error': 'Database transaction failed'})
            except Exception as db_err:
                print(f"DynamoDB Webhook Update failed: {db_err}")
                return reply(500, {'error': 'Database transaction failed'})

        # Route not found
        return reply(404, {'error': f'Route not found: {http_method} {path}'})

    except Exception as e:
        print(f"Error handling request: {e}")
        return reply(500, {'error': 'Internal server error'})
