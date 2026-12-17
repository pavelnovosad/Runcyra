import argparse
import os
import sys
import boto3

VALID_ENVIRONMENTS = {"staging", "production"}


def resolve_deploy_config(
    *,
    environment=None,
    function_name=None,
    region=None,
    zip_file_path=None,
):
    env_value = (environment or os.environ.get("ENVIRONMENT") or "production").strip().lower()
    if env_value not in VALID_ENVIRONMENTS:
        raise ValueError(
            f"Unsupported environment {env_value!r}; expected one of {sorted(VALID_ENVIRONMENTS)}"
        )

    resolved_fn = (
        function_name
        or os.environ.get("LAMBDA_FUNCTION_NAME")
        or f"runcyra-{env_value}-serverless-api"
    ).strip()
    resolved_region = (region or os.environ.get("AWS_REGION") or "eu-west-1").strip()
    resolved_zip = (zip_file_path or os.environ.get("LAMBDA_ZIP_PATH") or "lambda.zip").strip()

    return {
        "environment": env_value,
        "function_name": resolved_fn,
        "region": resolved_region,
        "zip_file_path": resolved_zip,
    }


def deploy(argv=None):
    parser = argparse.ArgumentParser(description="Update RunCyra Lambda function code for an environment.")
    parser.add_argument("--environment", choices=sorted(VALID_ENVIRONMENTS), default=None)
    parser.add_argument("--function-name", default=None)
    parser.add_argument("--region", default=None)
    parser.add_argument("--zip", dest="zip_file_path", default=None)
    args = parser.parse_args(argv)

    cfg = resolve_deploy_config(
        environment=args.environment,
        function_name=args.function_name,
        region=args.region,
        zip_file_path=args.zip_file_path,
    )

    print(f"Reading {cfg['zip_file_path']}...")
    with open(cfg["zip_file_path"], "rb") as f:
        zip_bytes = f.read()

    print(f"Initializing boto3 Lambda client in {cfg['region']}...")
    client = boto3.client("lambda", region_name=cfg["region"])

    print(f"Updating function code for {cfg['function_name']} ({cfg['environment']})...")
    try:
        response = client.update_function_code(
            FunctionName=cfg["function_name"],
            ZipFile=zip_bytes,
        )
        print("Success! Lambda function code updated successfully!")
        print(f"Function ARN: {response.get('FunctionArn')}")
        print(f"Last Modified: {response.get('LastModified')}")
    except Exception as e:
        print(f"Error updating function code: {e}")
        sys.exit(1)


if __name__ == "__main__":
    deploy()
