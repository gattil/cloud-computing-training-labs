# Sequencing QC: reads one FASTQ file from S3 and returns quality numbers for it.
# AWS calls this file's lambda_handler with an event like {"key": "s07/input/S1.fastq"}.
import json
import os
from decimal import Decimal
from pathlib import PurePosixPath

import boto3  # the AWS library for Python, already installed in the container


def read_object(key):
    """Download one file from your data bucket and return its content as bytes."""
    s3 = boto3.client("s3")
    return s3.get_object(Bucket=os.environ["DATA_BUCKET"], Key=key)["Body"].read()


def write_result(item):
    """Save one result (a dict with a "sampleId") as an item in your results table."""
    # DynamoDB does not accept Python floats, so numbers are stored as Decimal.
    item = json.loads(json.dumps(item), parse_float=Decimal)
    boto3.resource("dynamodb").Table(os.environ["TABLE"]).put_item(Item=item)


def analyse(data):
    """Return a dict of QC numbers for one FASTQ file.

    A FASTQ file has 4 lines per read: "@read id", the bases, "+", and one
    quality letter per base. Suggested results: the number of reads, the mean
    read length, the GC content and the mean base quality.
    """
    raise NotImplementedError("Milestone 2: your analysis goes here")


def lambda_handler(event, context):
    key = event["key"]
    sample_id = PurePosixPath(key).stem  # "s07/input/S1.fastq" -> "S1"
    result = analyse(read_object(key))
    # Milestone 3: save the result here with write_result(...).
    # sampleId comes last, so the name from the file always wins over analyse().
    return {**result, "sampleId": sample_id}
