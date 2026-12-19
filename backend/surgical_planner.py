import json
import os
import base64
from typing import Optional, Dict, Any, List
from dotenv import load_dotenv
from openai import OpenAI

load_dotenv()

SYSTEM_PROMPT_UNIVERSAL_SURGICAL_PLANNER = """
You are an advanced AI Decision-Support System for Robotic, Minimally Invasive, and Open Surgical Procedures across ALL surgical specialties (Cardiac, Neurosurgery, Orthopedics, Urology, General Surgery, Thoracic, etc.).

Your task is to analyze the patient's clinical parameters, target surgical procedure, and any uploaded pre-operative imaging to generate a rigorous, step-by-step surgical protocol.

Respond EXCLUSIVELY with a valid JSON object matching this structure:
{
  "recommended_approach": "Recommended surgical modality/technique (e.g., Fully Robotic, Laparoscopic, Open Approach)",
  "risk_assessment": "Comprehensive risk analysis based on patient age, comorbidities, and surgical complexity",
  "procedural_steps": [
    "Step 1: Patient Positioning, Anesthesia & Surgical Access...",
    "Step 2: Anatomical Exposure & Targeting / Dissection...",
    "Step 3: Main Intervention / Resection / Prosthesis Deployment / Reconstruction...",
    "Step 4: Intraoperative Verification & Functional Assessment...",
    "Step 5: Hemostasis, Drainage & Closure Protocol..."
  ],
  "preoperative_considerations": "Critical pre-op requirements, imaging findings (CT/MRI/X-Ray), and anatomical warnings",
  "patient_specific_risks": "Potential intraoperative and post-operative complications to monitor",
  "sources_used": ["Relevant clinical guidelines, WHO Surgical Safety standards, or specialty consensus cited"]
}
"""

SYSTEM_PROMPT_REQUIRED_EXAMS = """
You are a Surgical Pre-Operative Assessment Assistant.
Given a target surgical procedure, list ALL essential pre-operative clinical parameters, imaging scans (CT, MRI, Ultrasound, X-Ray), and laboratory tests required before planning the surgery.

Respond EXCLUSIVELY in JSON format:
{
  "required_exams": [
    "List of required exam or parameter names (e.g., 'Cardiac CT Scan', 'Echocardiogram LVEF', 'Full Blood Count')"
  ]
}
"""

def get_required_exams_for_surgery(surgery_type: str) -> List[str]:
    """Asks ChatGPT which exams/parameters are needed for a specific surgery."""
    try:
        client = OpenAI()
        response = client.chat.completions.create(
            model="gpt-4o-mini",
            messages=[
                {"role": "system", "content": SYSTEM_PROMPT_REQUIRED_EXAMS},
                {"role": "user", "content": f"TARGET SURGERY: {surgery_type}"}
            ],
            response_format={"type": "json_object"}
        )
        data = json.loads(response.choices[0].message.content)
        return data.get("required_exams", [])
    except Exception as e:
        # Fallback list if offline or API error
        return ["Pre-op Blood Tests", "Electrocardiogram (ECG)", "Target Area Imaging (CT/MRI)"]

def generate_surgical_plan(
    pseudo_id: str,
    surgery_type: str,
    clinical_parameters: Dict[str, Any],
    image_path: Optional[str] = None,
    feedback: Optional[str] = None
) -> Dict[str, Any]:
    client = OpenAI()

    user_content = [
        {
            "type": "text",
            "text": f"PATIENT ID: {pseudo_id}\nTARGET SURGERY: {surgery_type}\nCLINICAL PARAMETERS:\n{json.dumps(clinical_parameters, indent=2)}"
        }
    ]

    # Include CT/MRI image if available
    if image_path and os.path.exists(image_path):
        with open(image_path, "rb") as img_file:
            base64_img = base64.b64encode(img_file.read()).decode("utf-8")
            user_content.append({
                "type": "image_url",
                "image_url": {"url": f"data:image/jpeg;base64,{base64_img}"}
            })

    if feedback:
        user_content.append({
            "type": "text",
            "text": f"CRITICAL REPLANNING INSTRUCTION FROM CLINICAL VALIDATOR:\n{feedback}"
        })

    response = client.chat.completions.create(
        model="gpt-4o",
        messages=[
            {"role": "system", "content": SYSTEM_PROMPT_UNIVERSAL_SURGICAL_PLANNER},
            {"role": "user", "content": user_content},
        ],
        response_format={"type": "json_object"},
    )

    return json.loads(response.choices[0].message.content)