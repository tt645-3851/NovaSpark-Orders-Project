#!/bin/bash
# refresh-aws.sh — run this at the start of every Learner Lab session

cp credentials ~/.aws/credentials
echo "Credentials updated. Verifying..."
aws sts get-caller-identity
