import boto3
import sys

def deploy():
    zip_file_path = "lambda.zip"
    function_name = "runcyra-serverless-api"
    region = "eu-west-1"

    print(f"Reading {zip_file_path}...")
    with open(zip_file_path, "rb") as f:
        zip_bytes = f.read()

    print(f"Initializing boto3 Lambda client in {region}...")
    client = boto3.client("lambda", region_name=region)

    print(f"Updating function code for {function_name}...")
    try:
        response = client.update_function_code(
            FunctionName=function_name,
            ZipFile=zip_bytes
        )
        print("Success! Lambda function code updated successfully!")
        print(f"Function ARN: {response.get('FunctionArn')}")
        print(f"Last Modified: {response.get('LastModified')}")
    except Exception as e:
        print(f"Error updating function code: {e}")
        sys.exit(1)

if __name__ == "__main__":
    deploy()
