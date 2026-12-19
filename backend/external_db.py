import requests
from typing import Dict, Any, List

DB_API_URL = "https://aetab8pjmb.us-east-1.awsapprunner.com"

def run_select_query(sql: str, replacements: Dict[str, Any]) -> List[Dict[str, Any]]:
    payload = {"sql": sql, "replacements": replacements}
    response = requests.post(f"{DB_API_URL}/sql/select", json=payload)
    response.raise_for_status()
    return response.json().get("data", [])

def get_patient_profile(patient_id: str) -> Dict[str, Any]:
    """Retrive official data from the table patients_registration of the eHospital DB."""
    try:
        response = requests.get(f"{DB_API_URL}/table/patients_registration/{patient_id}")
        if response.status_code == 200:
            return response.json()
    except Exception:
        pass
    return {}