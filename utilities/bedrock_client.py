import json
import boto3

class BedrockClient:
    def __init__(self):
        self.bedrock = boto3.client("bedrock-runtime", region_name="eu-west-2")

    def generate(self, prompt):
        """Call Bedrock (Claude 3 Haiku) to get a response based on the prompt."""
        body = {
            "anthropic_version": "bedrock-2023-05-31",
            "max_tokens": 1000,
            "messages": [
                {
                    "role": "user",
                    "content": [
                        {
                            "type": "text",
                            "text": prompt
                        }
                    ]
                }
            ]
        }

        request = json.dumps(body)

        streaming_response = self.bedrock.invoke_model_with_response_stream(
            modelId="anthropic.claude-3-haiku-20240307-v1:0",
            body=request,
            contentType="application/json",
            accept="application/json"
        )

        response_text = ""
        for event in streaming_response["body"]:
            chunk = json.loads(event["chunk"]["bytes"])
            if chunk["type"] == "content_block_delta":
                response_text += chunk["delta"].get("text", "")

        return response_text
