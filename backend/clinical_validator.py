"""
clinical_validator.py

Generic Clinical Safety Validator for any surgical procedure.
Evaluates AI-generated surgical plans using OpenAI's gpt-4o-mini as an independent 
Clinical Auditor trained on Canadian Healthcare Governance Standards (CCS / CADTH / Health Canada).
"""

import json
import os
from typing import Dict, Any, Optional
from dotenv import load_dotenv
from openai import OpenAI

load_dotenv()

GUIDELINES_PATH = os.path.join(
    os.path.dirname(__file__), "knowledge_base", "ccs_guidelines.json"
)

def load_ccs_guidelines() -> list:
    """Reads universal Canadian guidelines from local JSON file."""
    if os.path.exists(GUIDELINES_PATH):
        with open(GUIDELINES_PATH, "r", encoding="utf-8") as f:
            return json.load(f)
    return []

GENERIC_VALIDATOR_PROMPT = """
You are an independent Clinical Safety Auditor for a Canadian Surgical Decision Support Platform.
Your task is to validate a proposed AI-generated surgical plan for ANY surgical procedure against the Canadian Universal Surgical Safety Standards (CCS/CADTH Framework).

TARGET SURGERY PROCEDURE: {surgery_type}

OFFICIAL CANADIAN GOVERNANCE STANDARDS:
{guidelines_db}

INSTRUCTIONS:
1. Thoroughly review the proposed plan and patient clinical data.
2. Evaluate if the plan violates any of the Canadian Universal Safety Standards or contains clinical hallucinations/dangerous recommendations.
3. Verify if required pre-operative imaging or missing critical parameters were appropriately identified.
4. If the surgical plan is clinically sound, safe, and adheres to the governance principles, set "is_valid" to true.
5. If the plan is unsafe, premature, lacks vital imaging, or misaligns with risk stratification, set "is_valid" to false, specify the "violated_guideline_id", and provide constructive feedback.

Respond EXCLUSIVELY in JSON with the following structure:
{{
  "is_valid": true/false,
  "violated_guideline_id": "CCS-GEN-XXX" or null,
  "feedback_for_replanning": "Detailed explanation of clinical safety assessment, rationale, or approval summary."
}}
"""

def validate_surgical_plan(
    proposed_plan_text: str,
    surgery_type: str,
    clinical_parameters: Optional[Dict[str, Any]] = None
) -> Dict[str, Any]:
    try:
        client = OpenAI()
        guidelines = load_ccs_guidelines()

        prompt = GENERIC_VALIDATOR_PROMPT.format(
            surgery_type=surgery_type,
            guidelines_db=json.dumps(guidelines, indent=2)
        )

        user_content = f"PROPOSED SURGICAL PLAN FOR: {surgery_type}\n\nPLAN DETAILS:\n{proposed_plan_text}"
        if clinical_parameters:
            user_content += f"\n\nPATIENT CLINICAL PARAMETERS:\n{json.dumps(clinical_parameters, indent=2)}"

        response = client.chat.completions.create(
            model="gpt-4o-mini",
            messages=[
                {"role": "system", "content": prompt},
                {"role": "user", "content": user_content},
            ],
            response_format={"type": "json_object"},
        )

        return json.loads(response.choices[0].message.content)

    except Exception as e:
        return {
            "is_valid": False,
            "violated_guideline_id": "VALIDATOR_SYSTEM_ERROR",
            "feedback_for_replanning": f"Clinical validator execution error: {str(e)}"
        }