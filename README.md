Terraform configuration for creating a SageMaker execution role and notebook instance for developing and running Python workflows in JupyterLab as part of the Cloud-Enabled Intelligent Systems course.

## Requirements

- Terraform 1.5 or later
- AWS credentials configured locally
- AWS permissions to create IAM roles and policies and SageMaker notebook instances

## Provision

From this directory, run:

```powershell
terraform init
terraform fmt -check
terraform validate
terraform plan
terraform apply
```

The defaults use AWS region `ap-south-1`, instance type `ml.t3.medium`, and a 5 GiB notebook volume. Set Terraform variables to change these values.

After provisioning, use the `sagemaker_notebook_instance_url` output to open the notebook environment. Create a Python notebook and run the Experiment 2 sample code there. The execution role is also used to access permitted SageMaker and S3 resources.

SageMaker notebook instances incur charges while running. Stop the instance when not in use. Remove the resources after the practical with:

```powershell
terraform destroy
```

## Experiment 3

Terraform also creates a private, encrypted S3 bucket and grants the execution role access to it. The bucket name is derived from the AWS account and region and is available as `lab3_s3_bucket_name`.

Upload `lab3.py` to JupyterLab (or clone this repository there), install any missing Python packages, and run it from the directory containing the script:

```python
%pip install sagemaker pandas numpy scikit-learn
%run lab3.py
```

The script generates a synthetic house-price dataset, splits it into training and validation CSV files, uploads them to S3, trains a SageMaker Linear Learner regressor, predicts the price for a 2,000-square-foot house, and deletes the inference endpoint and model afterward. Training and inference use `ml.m5.large` and `ml.c5.large` instances. The temporary endpoint can incur charges while running.

The bucket and uploaded data remain until `terraform destroy`. The bucket is configured for force deletion, so destroying the Terraform project also deletes its contents.
