import zipfile
import os
import subprocess
import sys

def package():
    zip_path = "lambda.zip"
    lambda_dir = "lambda"
    
    # Install dependencies locally in the lambda folder
    print("Installing redis client dependencies...")
    try:
        subprocess.check_call([sys.executable, "-m", "pip", "install", "redis", "-t", lambda_dir])
    except Exception as e:
        print(f"Warning: pip install failed ({e}). Attempting packaging anyway.")
        
    print(f"Packaging {lambda_dir} directory recursively into {zip_path}...")
    with zipfile.ZipFile(zip_path, 'w', zipfile.ZIP_DEFLATED) as zipf:
        for root, dirs, files in os.walk(lambda_dir):
            # Skip python caching directories
            if '__pycache__' in root:
                continue
            for file in files:
                file_path = os.path.join(root, file)
                # Calculate path relative to lambda_dir so that lambda_function.py is at the zip root
                arcname = os.path.relpath(file_path, lambda_dir)
                zipf.write(file_path, arcname=arcname)
                
    print("Lambda zip package successfully created!")

if __name__ == "__main__":
    package()
