#!/bin/bash
# Ollama Model Setup for PII Detection
# This script ensures the required AI model is available for local PII validation

echo " Setting up Ollama for PII detection..."

# Wait for Ollama to be ready
echo " Waiting for Ollama service to start..."
sleep 10

# Pull Llama 3.2 3B model (lightweight, fast, good for PII detection)
echo " Pulling Llama 3.2 3B model..."
docker exec synergytechhub-ollama ollama pull llama3.2:3b

# Verify model is available
echo " Verifying model installation..."
docker exec synergytechhub-ollama ollama list

echo " Ollama setup complete!"
echo ""
echo "Model: llama3.2:3b (2GB)"
echo "Purpose: Local PII validation (100% on-premise)"
echo "Features: Person name detection, context validation, false positive filtering"
