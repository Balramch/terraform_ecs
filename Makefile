# Makefile for common Terraform operations

.PHONY: help init plan apply destroy fmt validate clean

ENVIRONMENT ?= dev
TF_VARS_FILE = environments/$(ENVIRONMENT)/terraform.tfvars

help:
	@echo "Available commands:"
	@echo "  make init          - Initialize Terraform"
	@echo "  make plan          - Plan infrastructure changes"
	@echo "  make apply         - Apply infrastructure changes"
	@echo "  make destroy       - Destroy infrastructure"
	@echo "  make fmt           - Format Terraform files"
	@echo "  make validate      - Validate Terraform configuration"
	@echo "  make clean         - Clean Terraform files"
	@echo ""
	@echo "Usage: ENVIRONMENT=dev|prod make [command]"

init:
	terraform init

plan:
	terraform plan -var-file=$(TF_VARS_FILE) -out=tfplan

apply:
	terraform apply tfplan

destroy:
	terraform destroy -var-file=$(TF_VARS_FILE)

fmt:
	terraform fmt -recursive

validate:
	terraform validate

clean:
	rm -rf .terraform tfplan
