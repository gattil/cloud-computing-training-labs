# AWS's own Python image for Lambda functions. Unlike Day 1 Lab 2 (a web
# server), this container just answers one call at a time: no web adapter.
FROM public.ecr.aws/lambda/python:3.12

# Install the Python libraries first, so Docker can reuse this step
# when only your code changes.
COPY requirements.txt ${LAMBDA_TASK_ROOT}
RUN pip install -r requirements.txt

COPY handler.py ${LAMBDA_TASK_ROOT}

# file name "handler", function name "lambda_handler"
CMD ["handler.lambda_handler"]
