# Microscopy: reads one grayscale image of cells from S3 and returns measurements.
# AWS calls this file's lambda_handler with an event like {"key": "s07/input/cells1.png"}.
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
    """Return a dict of measurements for one PNG image (for example the cell count).

    Cells are bright spots on a dark background. One way: turn the image into
    an array of numbers, keep the pixels brighter than a threshold, then count
    the groups of touching bright pixels ("connected components").
    The container has Pillow (PIL), numpy and scipy installed for this. Import
    them here, inside the function, for example: from scipy import ndimage
    """
    raise NotImplementedError("Milestone 2: your analysis goes here")


def lambda_handler(event, context):
    key = event["key"]
    sample_id = PurePosixPath(key).stem  # "s07/input/cells1.png" -> "cells1"
    result = analyse(read_object(key))
    # Milestone 3: save the result here with write_result(...).
    # sampleId comes last, so the name from the file always wins over analyse().
    return {**result, "sampleId": sample_id}
