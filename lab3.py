import os
import uuid

import boto3
import numpy as np
import pandas as pd
import sagemaker
from sklearn.model_selection import train_test_split
from sagemaker import image_uris
from sagemaker.deserializers import JSONDeserializer
from sagemaker.estimator import Estimator
from sagemaker.inputs import TrainingInput
from sagemaker.serializers import CSVSerializer

region = boto3.Session().region_name
account_id = boto3.client("sts", region_name=region).get_caller_identity()["Account"]
bucket = f"ceis-lab3-{account_id}-{region}"
prefix = "linear-regression"
role = sagemaker.get_execution_role()
session = sagemaker.Session()

rng = np.random.default_rng(42)
area = rng.integers(800, 3500, size=200)
price = 50 + 0.0275 * area + rng.normal(0, 5, size=200)
df = pd.DataFrame({"Price": price, "Area": area})
train_df, val_df = train_test_split(df, test_size=0.2, random_state=42)

os.makedirs("data", exist_ok=True)
train_df[["Price", "Area"]].to_csv("data/train.csv", header=False, index=False)
val_df[["Price", "Area"]].to_csv("data/validation.csv", header=False, index=False)

train_s3 = session.upload_data(
    "data/train.csv",
    bucket=bucket,
    key_prefix=f"{prefix}/train",
)
validation_s3 = session.upload_data(
    "data/validation.csv",
    bucket=bucket,
    key_prefix=f"{prefix}/validation",
)

estimator = Estimator(
    image_uri=image_uris.retrieve(framework="linear-learner", region=region),
    role=role,
    instance_count=1,
    instance_type="ml.m5.large",
    output_path=f"s3://{bucket}/{prefix}/output",
    sagemaker_session=session,
)
estimator.set_hyperparameters(
    feature_dim=1,
    predictor_type="regressor",
    mini_batch_size=32,
    epochs=20,
)
estimator.fit(
    {
        "train": TrainingInput(train_s3, content_type="text/csv"),
        "validation": TrainingInput(validation_s3, content_type="text/csv"),
    }
)

predictor = None
try:
    predictor = estimator.deploy(
        initial_instance_count=1,
        instance_type="ml.c5.large",
        endpoint_name=f"ceis-lab3-linear-regression-{uuid.uuid4().hex[:8]}",
        serializer=CSVSerializer(),
        deserializer=JSONDeserializer(),
    )
    result = predictor.predict("2000")
    print("Training records:", len(train_df))
    print("Validation records:", len(val_df))
    print("Prediction for 2000 sq. ft.:", result)
finally:
    if predictor is not None:
        predictor.delete_endpoint(delete_endpoint_config=True)
        predictor.delete_model()
