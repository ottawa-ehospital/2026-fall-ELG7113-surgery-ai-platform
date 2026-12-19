"""
recovery_monitor.py

Evaluates post-operative data from both patients and surgeons to detect clinical 
anomalies, identify plan deviations, and trigger alerts.
"""

from typing import Optional, Dict, Any


def check_patient_recovery_anomaly(
    pain_level: int, 
    fever_celsius: Optional[float], 
    shortness_of_breath: bool
) -> Dict[str, Any]:
    """
    Evaluates patient weekly recovery logs to detect postoperative complications.
    """
    reasons = []
    is_anomaly = False

    # 1. Pain Level Threshold
    if pain_level >= 7:
        is_anomaly = True
        reasons.append(f"Critical pain level reported ({pain_level}/10)")

    # 2. Fever Threshold
    if fever_celsius is not None and fever_celsius >= 38.0:
        is_anomaly = True
        reasons.append(f"Elevated body temperature ({fever_celsius}°C)")

    # 3. Dyspnea / Shortness of Breath
    if shortness_of_breath:
        is_anomaly = True
        reasons.append("Acute shortness of breath / dyspnea detected")

    return {
        "anomaly_detected": is_anomaly,
        "status_flag": "FLAG_SURGEON_ALERT" if is_anomaly else "LOG_NORMAL",
        "reasons": reasons
    }


def evaluate_surgeon_plan_deviation(
    recommended_approach: str,
    procedure_executed: str,
    complications: Optional[str]
) -> Dict[str, Any]:
    """
    Evaluates post-operative surgeon feedback to detect intraoperative plan 
    deviations or unhandled clinical complications.
    """
    has_deviation = recommended_approach.upper() != procedure_executed.upper()
    has_complications = bool(complications and complications.strip())

    return {
        "plan_deviated": has_deviation,
        "complications_reported": has_complications,
        "audit_flag": "PLAN_DEVIATION_LOGGED" if has_deviation else "PLAN_EXECUTED_AS_INTENDED"
    }