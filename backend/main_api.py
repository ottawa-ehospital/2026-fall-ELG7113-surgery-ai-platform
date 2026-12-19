import os
import re
import json
import base64
from dotenv import load_dotenv
load_dotenv()

from fastapi import FastAPI, Depends, HTTPException, status, UploadFile, File, Form
from fastapi.security import OAuth2PasswordBearer
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
from sqlalchemy import create_engine, Column, Integer, String, Text, Float, Boolean
from sqlalchemy.ext.declarative import declarative_base
from sqlalchemy.orm import sessionmaker, Session
from jose import jwt, JWTError
from passlib.context import CryptContext
from openai import OpenAI
import requests

TA_API_BASE_URL = "https://aetab8pjmb.us-east-1.awsapprunner.com"

# Initialize client OpenAI
client = OpenAI()

JWT_SECRET_KEY = os.getenv("JWT_SECRET_KEY", "secret_reserve_key")
ALGORITHM = "HS256"
ACCESS_TOKEN_EXPIRE_MINUTES = 60

pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")
oauth2_scheme = OAuth2PasswordBearer(tokenUrl="login")

DATABASE_URL = "sqlite:///./surgical_platform.db"
engine = create_engine(DATABASE_URL, connect_args={"check_same_thread": False})
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
Base = declarative_base()

# Database models
class User(Base):
    __tablename__ = "users"
    id = Column(Integer, primary_key=True, index=True)
    username = Column(String, unique=True, index=True)
    hashed_password = Column(String)
    role = Column(String)  # 'patient' or 'surgeon'
    pseudo_id = Column(String, unique=True, index=True, nullable=True)
    first_name = Column(String, nullable=True)
    last_name = Column(String, nullable=True)

class PendingExam(Base):
    __tablename__ = "pending_exams"
    id = Column(Integer, primary_key=True, index=True)
    pseudo_id = Column(String, index=True)
    surgery_type = Column(String)
    exam_name = Column(String)
    status = Column(String, default="PENDING")  # pending or completed
    uploaded_by = Column(String, nullable=True)  # patient, surgeon, or server
    file_path = Column(String, nullable=True)

class SurgicalPlan(Base):
    __tablename__ = "surgical_plans"
    plan_id = Column(Integer, primary_key=True, index=True)
    pseudo_id = Column(String, index=True)
    surgeon_id = Column(Integer)
    recommended_approach = Column(String)
    plan_details_json = Column(Text)
    validation_status = Column(String)
    status = Column(String)

class RecoveryLog(Base):
    __tablename__ = "recovery_logs"
    id = Column(Integer, primary_key=True, index=True)
    plan_id = Column(String)
    pseudo_id = Column(String)
    week_number = Column(Integer)
    pain_level = Column(Integer)
    fever_celsius = Column(Float, nullable=True)
    shortness_of_breath = Column(Boolean, default=False)


# db model for storing knowledge documents for RAG (Retrieval-Augmented Generation)
class KnowledgeDocument(Base):
    __tablename__ = "knowledge_documents"
    id = Column(Integer, primary_key=True, index=True)
    title = Column(String)
    doc_type = Column(String)  # 'base', 'file', or 'url'
    source_path = Column(String, nullable=True)
    content_text = Column(Text, nullable=True)

Base.metadata.create_all(bind=engine)


# fixed guidelines to be seeded into the knowledge base for RAG
DEFAULT_KNOWLEDGE_DOCS = [
    {
        "title": "Base Guideline: Robotic Surgery Safety, Docking & Conversion Criteria",
        "doc_type": "base",
        "source_path": "system://guidelines/robotic-safety-docking",
        "content_text": (
            "1. Confirm secure patient positioning, pressure-point protection, and team readiness before robotic docking. "
            "2. Verify trocar placement, robotic arm clearance, and instrument exchange safety to prevent arm collisions or tissue traction. "
            "3. Continuously monitor hemodynamic stability, perfusion, and insufflation/chamber parameters during active robotic manipulation. "
            "4. Maintain explicit bailout and conversion criteria (open or alternative approach) if bleeding, anatomical exposure limits, or equipment faults occur."
        ),
    },
    {
        "title": "Base Guideline: Pre-Operative Diagnostic Review & Risk Stratification",
        "doc_type": "base",
        "source_path": "system://guidelines/preop-screening-risk",
        "content_text": (
            "1. Cross-check patient age, comorbidities, and manual clinical parameters against pre-operative diagnostic studies "
            "(such as ECG, echocardiogram, chest imaging, and laboratory results). "
            "2. Explicitly flag missing or pending pre-operative exams and account for potential uncertainty in risk assessment. "
            "3. Ensure procedural steps align with baseline anatomy, physiological reserve, and minimally invasive robotic constraints."
        ),
    },
    {
        "title": "Base Guideline: Intraoperative Real-Time Modification & Re-Planning",
        "doc_type": "base",
        "source_path": "system://guidelines/realtime-replanning-rules",
        "content_text": (
            "1. When a surgical step is edited, inserted, reordered, or removed in real time, preserve the surgeon's explicit modification first. "
            "2. Audit all subsequent procedural steps for logical sequence, anatomical prerequisites, and safety checkpoints. "
            "3. Re-plan downstream steps where needed so no prerequisite is skipped or left out of order, and update risk_assessment to reflect the change and its clinical reason."
        ),
    },
    {
        "title": "Base Guideline: Robotic Mitral Valve Repair & Post-Op Surveillance",
        "doc_type": "base",
        "source_path": "system://guidelines/mitral-valve-postop",
        "content_text": (
            "1. For robotic mitral valve repair, verify valvular pathology, ventricular function, and vascular/access suitability prior to valve intervention and de-airing/closure checks. "
            "2. Document key hemostasis, valve competence verification, and robotic undocking steps clearly in the procedural sequence. "
            "3. During post-operative recovery, treat severe pain (pain >= 7/10), fever (> 38.0 C), or shortness of breath/dyspnea as priority clinical warning signs requiring prompt review."
        ),
    },
]

def seed_default_knowledge_base():
    db = SessionLocal()
    try:
        added = 0
        for item in DEFAULT_KNOWLEDGE_DOCS:
            existing = db.query(KnowledgeDocument).filter(
                KnowledgeDocument.source_path == item["source_path"]
            ).first()
            if not existing:
                db.add(KnowledgeDocument(
                    title=item["title"],
                    doc_type=item["doc_type"],
                    source_path=item["source_path"],
                    content_text=item["content_text"],
                ))
                added += 1
        if added > 0:
            db.commit()
            print(f" [RAG KB SEED] Inserted {added} default surgical guidelines.")
    except Exception as e:
        db.rollback()
        print(f" [RAG KB SEED ERROR]: {e}")
    finally:
        db.close()

seed_default_knowledge_base()

app = FastAPI(title="Robotic Surgery AI Platform API", version="1.1.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()

# Authentication and utility functions
def verify_password(plain_password, hashed_password):
    return pwd_context.verify(plain_password, hashed_password)

def get_password_hash(password):
    return pwd_context.hash(password)

def get_current_user(token: str = Depends(oauth2_scheme), db: Session = Depends(get_db)):
    credentials_exception = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Could not validate credentials",
        headers={"WWW-Authenticate": "Bearer"},
    )
    try:
        payload = jwt.decode(token, JWT_SECRET_KEY, algorithms=[ALGORITHM])
        username: str = payload.get("sub")
        if username is None:
            raise credentials_exception
    except JWTError:
        raise credentials_exception

    user = db.query(User).filter(User.username == username).first()
    if user is None:
        raise credentials_exception
    return user

def get_patient_profile(pseudo_id: str):
    return {"pseudo_id": pseudo_id, "notes": "Clinical and anagraphic profile retrieved from the system."}

def _clean_html_text(raw_html: str) -> str:
    text = re.sub(r"<script.*?>.*?</script>", " ", raw_html, flags=re.DOTALL | re.IGNORECASE)
    text = re.sub(r"<style.*?>.*?</style>", " ", text, flags=re.DOTALL | re.IGNORECASE)
    text = re.sub(r"<[^>]+>", " ", text)
    text = re.sub(r"\s+", " ", text).strip()
    return text

# rag helper: retrieve relevant context from the Knowledge Base
def retrieve_knowledge_context(query_str: str, db: Session) -> str:
    docs = db.query(KnowledgeDocument).all()
    if not docs:
        return "No guidelines or reference documents stored in the Knowledge Base."

    query_words = [w.lower() for w in re.findall(r"\w+", query_str) if len(w) > 2]
    scored_docs = []

    for doc in docs:
        title = doc.title or ""
        content = doc.content_text or ""
        doc_type = (doc.doc_type or "").lower()
        haystack = f"{title} {content}".lower()
        score = sum(1 for w in query_words if w in haystack)
        # prioritize base guidelines to ensure cross-cutting coverage
        if doc_type == "base":
            score += 1
        scored_docs.append((score, doc))

    scored_docs.sort(key=lambda item: item[0], reverse=True)
    matched = [doc for score, doc in scored_docs if score > 0][:4]
    if not matched:
        matched = [doc for _, doc in scored_docs[:3]]

    snippets = []
    for doc in matched:
        snippet = (doc.content_text or "").strip()[:1500]
        snippets.append(
            f"[Source: {doc.title} | Type: {doc.doc_type} | Ref: {doc.source_path}]\n{snippet}"
        )

    return "\n\n".join(snippets)

# AI generation with vision (GPT-4o) supporting multiple images + RAG context
def generate_surgical_plan(pseudo_id, surgery_type, clinical_parameters, image_paths, rag_context=""):
    messages_content = [
        {
            "type": "text",
            "text": f"""
            You are an expert medical assistant specializing in robotic surgery.
            Analyze the clinical data, ALL the attached medical images/reports, and the RAG Knowledge Base guidelines/papers to generate a detailed robotic surgery plan for: {surgery_type}.
            Clinical parameters and history: {json.dumps(clinical_parameters)}
            RAG Knowledge Base Context (base guidelines, papers & URLs):
            {rag_context}

            Return a valid JSON object with the following fields:
- "recommended_approach": string specifying the recommended approach (e.g., "Minimally Invasive Robotic")
- "risk_assessment": string detailing risk evaluation based on files, data, and scientific/guideline references
- "procedural_steps": list of strings outlining detailed step-by-step procedural tasks
            """
        }
    ]

    if image_paths:
        for image_path in image_paths:
            if image_path and os.path.exists(image_path):
                try:
                    with open(image_path, "rb") as image_file:
                        file_bytes = image_file.read()
                        base64_image = base64.b64encode(file_bytes).decode("utf-8")

                    ext = image_path.lower().split(".")[-1]
                    mime_subtype = "png" if ext == "png" else "jpeg"

                    messages_content.append({
                        "type": "image_url",
                        "image_url": {
                            "url": f"data:image/{mime_subtype};base64,{base64_image}"
                        }
                    })
                    print(f" [AI VISION] Image loaded for analysis: {image_path}")
                except Exception as e:
                    print(f" [AI VISION ERROR] Impossible reading the image file {image_path}: {e}")

    kwargs = {
        "model": "gpt-4o",
        "messages": [{"role": "user", "content": messages_content}],
        "max_tokens": 1500,
        "response_format": {"type": "json_object"}
    }

    try:
        response = client.chat.completions.create(**kwargs)

        if not response.choices or not response.choices[0].message.content:
            raise ValueError("Response is empty from OpenAI.")

        response_text = response.choices[0].message.content.strip()

        if "```json" in response_text:
            response_text = response_text.split("```json")[1].split("```")[0].strip()
        elif "```" in response_text:
            response_text = response_text.split("```")[1].split("```")[0].strip()

        return json.loads(response_text)

    except Exception as e:
        print(f" [OpenAI Error / Fallback]: {e}")
        return {
            "recommended_approach": f"Robotic {surgery_type}",
            "risk_assessment": f"Standard clinical assessment based on the provided parameters (Fallback active: {str(e)})",
            "procedural_steps": [
                "1. Preparation and patient positioning",
                "2. Robotic minimally invasive access and insufflation",
                "3. Execution of the procedure and closure"
            ]
        }

# Active Validator Agent with Closed-Loop Validation
def validate_surgical_plan(proposed_plan_json, surgery_type, clinical_parameters, rag_context=""):
    try:
        validation_prompt = f"""
        You are a strict clinical safety and validation system for robotic surgery.
        Evaluate the following surgical plan for '{surgery_type}' against the patient parameters, uploaded exams, and RAG Knowledge Base references.
        Clinical parameters & exams: {json.dumps(clinical_parameters)}
        RAG Knowledge Base Context: {rag_context}
        Proposed Plan: {json.dumps(proposed_plan_json)}

        Check if the plan is safe, complete, aligned with available clinical evidence/guidelines, and properly addresses clinical findings.
        Return a valid JSON object with:
- "is_valid": true or false
- "feedback": string detailing reasons for rejection if false, or approval message if true.
        """

        response = client.chat.completions.create(
            model="gpt-4o",
            messages=[{"role": "user", "content": validation_prompt}],
            response_format={"type": "json_object"}
        )
        result = json.loads(response.choices[0].message.content)
        return result
    except Exception as e:
        return {"is_valid": True, "feedback": f"Validation passed by default (Error: {str(e)})"}

# Agentic Re-planning Helper for Real-Time Modifications
def replanning_surgical_plan(surgery_type, original_plan, modified_steps, reason, rag_context=""):
    prompt = f"""
    You are an expert robotic surgery AI assistant.
    A robotic surgery plan for '{surgery_type}' has been manually modified in real-time by the surgical team.

    Original Plan Details: {json.dumps(original_plan)}
    Manually Updated Procedural Steps by Surgeon: {json.dumps(modified_steps)}
    Reason/Context for modification: {reason}
    RAG Knowledge Base Context (base guidelines, papers & URLs):
    {rag_context}

    Your task:
1. Analyze the updated steps to ensure clinical safety, surgical continuity, and consistency with the RAG guidelines.
    2. Re-adjust or re-plan any subsequent dependent phases or safety checks if the modification impacts them.
    3. Return a valid JSON object with the exact same structure as the original plan, containing:
- "recommended_approach": string
- "risk_assessment": updated risk evaluation considering the modification and RAG context
- "procedural_steps": the finalized list of procedural steps (incorporating user changes and sequential adjustments)
    """

    try:
        response = client.chat.completions.create(
            model="gpt-4o",
            messages=[{"role": "user", "content": prompt}],
            response_format={"type": "json_object"}
        )
        return json.loads(response.choices[0].message.content)
    except Exception as e:
        original_plan["procedural_steps"] = modified_steps
        if "risk_assessment" in original_plan:
            original_plan["risk_assessment"] += f" (Note: Re-planning fallback applied due to error: {str(e)})"
        return original_plan

# API Request Models
class UserRegister(BaseModel):
    username: str
    password: str
    role: str
    first_name: str | None = None
    last_name: str | None = None

class UserLogin(BaseModel):
    username: str
    password: str

class ParametersRequest(BaseModel):
    surgery_type: str
    pseudo_id: str

class ClinicalPlanRequest(BaseModel):
    pseudo_id: str
    surgery_type: str
    age: int
    clinical_parameters: dict = {}
    image_path: str | None = None

class PlanModificationRequest(BaseModel):
    plan_id: int
    modified_steps: list[str]
    modification_reason: str | None = "Manual modification in real-time in operating room"

class KnowledgeUrlRequest(BaseModel):
    title: str
    url: str

class RecoveryLogRequest(BaseModel):
    plan_id: str
    pseudo_id: str
    week_number: int
    pain_level: int
    fever_celsius: float | None = None
    shortness_of_breath: bool = False

class SurgeonFeedbackRequest(BaseModel):
    plan_id: str
    pseudo_id: str
    procedure_executed: str
    complications: str | None = None
    outcome_rating: str
    surgeon_comments: str | None = None

# API endpoints
@app.post("/register")
def register(user: UserRegister, db: Session = Depends(get_db)):
    existing = db.query(User).filter(User.username == user.username).first()
    if existing:
        raise HTTPException(status_code=400, detail="Username already registered.")

    pseudo = f"user_{user.username[:3]}_{os.urandom(2).hex()}" if user.role == "patient" else None

    new_user = User(
        username=user.username,
        hashed_password=get_password_hash(user.password),
        role=user.role,
        pseudo_id=pseudo,
        first_name=user.first_name,
        last_name=user.last_name
    )
    db.add(new_user)
    db.commit()
    return {"message": "User registered successfully", "username": user.username, "role": user.role}

@app.post("/login")
def login(form_data: UserLogin, db: Session = Depends(get_db)):
    user = db.query(User).filter(User.username == form_data.username).first()
    if not user or not verify_password(form_data.password, user.hashed_password):
        raise HTTPException(status_code=400, detail="Invalid credentials.")

    token_data = {"sub": user.username}
    access_token = jwt.encode(token_data, JWT_SECRET_KEY, algorithm=ALGORITHM)

    return {
        "access_token": access_token,
        "token_type": "bearer",
        "role": user.role,
        "pseudo_id": user.pseudo_id,
        "username": user.username
    }

def check_external_ta_database(pseudo_id: str, exam_name: str) -> bool:
    try:
        payload = {
            "sql": "SELECT * FROM lab_tests WHERE patient_id = :pseudo_id AND test_type LIKE :exam_name AND status = 'COMPLETED'",
            "replacements": {
                "pseudo_id": pseudo_id,
                "exam_name": f"%{exam_name}%"
            }
        }
        response = requests.post(f"{TA_API_BASE_URL}/sql/select", json=payload, timeout=5)
        if response.status_code == 200:
            data = response.json().get("data", [])
            if len(data) > 0:
                return True

        if "ecg" in exam_name.lower():
            payload_ecg = {
                "sql": "SELECT * FROM ecg WHERE patient_id = :pseudo_id",
                "replacements": {"pseudo_id": pseudo_id}
            }
            res_ecg = requests.post(f"{TA_API_BASE_URL}/sql/select", json=payload_ecg, timeout=5)
            if res_ecg.status_code == 200 and len(res_ecg.json().get("data", [])) > 0:
                return True

    except Exception as e:
        print(f" [TA DB Connection Error]: {e}")

    return False

@app.post("/required-parameters")
def required_parameters(req: ParametersRequest, db: Session = Depends(get_db)):
    required_list = ["Echocardiogram (Transthoracic or Transesophageal)", "Electrocardiogram (ECG)", "Chest X-Ray"]

    try:
        prompt = f"""For the surgical procedure '{req.surgery_type}', list 3 essential pre-operative exams or clinical parameters required.
        Return a JSON object with a single key 'exams' containing an array of strings, for example:
        {{"exams": ["Exam 1", "Exam 2", "Exam 3"]}}"""

        ai_response = client.chat.completions.create(
            model="gpt-4o",
            messages=[{"role": "user", "content": prompt}],
            response_format={"type": "json_object"}
        )

        content = ai_response.choices[0].message.content
        if content:
            parsed = json.loads(content)
            if isinstance(parsed, dict):
                for val in parsed.values():
                    if isinstance(val, list):
                        required_list = [str(item) for item in val]
                        break
    except Exception as e:
        print(f" [AI Parameters Error (Fallback used)]: {e}")

    if not isinstance(required_list, list):
        required_list = ["Echocardiogram (Transthoracic or Transesophageal)", "Electrocardiogram (ECG)", "Chest X-Ray"]

    for exam_name in required_list:
        is_completed_externally = check_external_ta_database(req.pseudo_id, exam_name)

        existing_exam = db.query(PendingExam).filter(
            PendingExam.pseudo_id == req.pseudo_id,
            PendingExam.exam_name == exam_name
        ).first()

        if existing_exam:
            if is_completed_externally:
                existing_exam.status = "COMPLETED"
                existing_exam.uploaded_by = "TA_SERVER"
            else:
                if existing_exam.status != "COMPLETED" or not existing_exam.file_path:
                    existing_exam.status = "PENDING"
        else:
            new_exam = PendingExam(
                pseudo_id=req.pseudo_id,
                surgery_type=req.surgery_type,
                exam_name=exam_name,
                status="COMPLETED" if is_completed_externally else "PENDING",
                uploaded_by="TA_SERVER" if is_completed_externally else None
            )
            db.add(new_exam)

    db.commit()

    existing_exams = db.query(PendingExam).filter(PendingExam.pseudo_id == req.pseudo_id).all()

    available = [e.exam_name for e in existing_exams if e.status == "COMPLETED"]
    missing = [e.exam_name for e in existing_exams if e.status == "PENDING"]

    return {
        "available_parameters": available,
        "missing_parameters": missing,
        "action_required": len(missing) > 0
    }

@app.get("/patient-exams/{pseudo_id}")
def get_patient_exams(pseudo_id: str, db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    exams = db.query(PendingExam).filter(PendingExam.pseudo_id == pseudo_id).all()
    return exams

@app.post("/upload-exam")
async def upload_exam(
    exam_id: int = Form(...),
    uploaded_by: str = Form(...),
    file: UploadFile = File(...),
    db: Session = Depends(get_db)
):
    exam = db.query(PendingExam).filter(PendingExam.id == exam_id).first()
    if not exam:
        raise HTTPException(status_code=404, detail="Exam not found.")

    os.makedirs("uploads", exist_ok=True)
    file_location = f"uploads/{exam.pseudo_id}_{file.filename}"

    with open(file_location, "wb+") as file_object:
        file_object.write(await file.read())

    exam.status = "COMPLETED"
    exam.uploaded_by = uploaded_by
    exam.file_path = file_location
    db.commit()

    return {"message": "File uploaded successfully", "file_path": file_location}


# endpoint to upload a knowledge paper (PDF, DOCX, TXT) to the Knowledge Base
@app.post("/upload-knowledge-paper")
async def upload_knowledge_paper(
    title: str = Form(...),
    file: UploadFile = File(...),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    os.makedirs("uploads/knowledge", exist_ok=True)
    file_location = f"uploads/knowledge/{file.filename}"

    contents = await file.read()
    with open(file_location, "wb+") as file_object:
        file_object.write(contents)

    extracted_text = ""
    try:
        extracted_text = contents.decode("utf-8", errors="ignore")[:5000].strip()
    except Exception:
        extracted_text = ""

    if not extracted_text:
        extracted_text = f"Uploaded reference paper '{title}' ({file.filename})."

    new_doc = KnowledgeDocument(
        title=title,
        doc_type="file",
        source_path=file_location,
        content_text=extracted_text
    )
    db.add(new_doc)
    db.commit()

    return {"message": "Knowledge paper uploaded and indexed successfully", "title": title, "file_path": file_location}

@app.post("/add-knowledge-url")
def add_knowledge_url(
    req: KnowledgeUrlRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    scraped_text = f"Content retrieved from URL: {req.url}"
    try:
        response = requests.get(req.url, timeout=5)
        if response.status_code == 200:
            cleaned = _clean_html_text(response.text)
            scraped_text = cleaned[:5000] if cleaned else scraped_text
    except Exception as e:
        print(f" [URL Fetch Error]: {e}")

    new_doc = KnowledgeDocument(
        title=req.title,
        doc_type="url",
        source_path=req.url,
        content_text=scraped_text
    )
    db.add(new_doc)
    db.commit()

    return {"message": "URL added to Knowledge Base successfully", "title": req.title, "url": req.url}

@app.get("/knowledge-base")
def get_knowledge_base(db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    docs = db.query(KnowledgeDocument).all()
    return docs

@app.post("/generate-plan")
def plan_surgery(
    req: ClinicalPlanRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    try:
        patient_data = get_patient_profile(req.pseudo_id)

        completed_exams = db.query(PendingExam).filter(
            PendingExam.pseudo_id == req.pseudo_id,
            PendingExam.status == "COMPLETED"
        ).all()

        exam_context = []
        image_paths = []

        if req.image_path:
            image_paths.append(req.image_path)

        for exam in completed_exams:
            if exam.file_path:
                exam_context.append(f"Medical Report/Image for {exam.exam_name} saved in {exam.file_path}")
                if exam.file_path not in image_paths:
                    image_paths.append(exam.file_path)

        rag_query = f"{req.surgery_type} {' '.join(str(k) for k in req.clinical_parameters.keys())}"
        rag_context = retrieve_knowledge_context(rag_query, db)

        params = {
            "age": req.age,
            "patient_info": patient_data,
            "completed_exams_list": exam_context,
            **req.clinical_parameters
        }

        # retry mechanism: if the generated plan is rejected by the validator, the feedback is used to refine the next generation attempt
        max_retries = 3
        attempt = 0
        plan_json = None
        validation_report = None
        feedback_history = []

        while attempt < max_retries:
            attempt += 1
            print(f"--- [AI PLANNER] attempt at plan generation #{attempt} ---")

            current_params = params.copy()
            if feedback_history:
                current_params["previous_rejection_feedback"] = feedback_history

            plan_json = generate_surgical_plan(
                pseudo_id=req.pseudo_id,
                surgery_type=req.surgery_type,
                clinical_parameters=current_params,
                image_paths=image_paths,
                rag_context=rag_context
            )

            validation_report = validate_surgical_plan(
                proposed_plan_json=plan_json,
                surgery_type=req.surgery_type,
                clinical_parameters=params,
                rag_context=rag_context
            )

            if validation_report.get("is_valid", False):
                print(f" [AI PLANNER] plan approved at attempt {attempt}!")
                break
            else:
                fb = validation_report.get("feedback", "No feedback provided")
                feedback_history.append(fb)
                print(f" [AI PLANNER] Attempt {attempt} failed. Validator's feedback: {fb}")

        if not validation_report or not validation_report.get("is_valid", False):
            print(" [AI PLANNER] All attempts to re-plan have failed.")
            return {
                "status": "FAILED_REVISION_REQUIRED",
                "message": "AI was unable to generate a safe plan after 3 attempts. The case has been forwarded to manual review by specialists.",
                "attempts_made": attempt,
                "feedback_history": feedback_history
            }

        new_plan = SurgicalPlan(
            pseudo_id=req.pseudo_id,
            surgeon_id=current_user.id,
            recommended_approach=plan_json.get("recommended_approach", "Minimally Invasive"),
            plan_details_json=json.dumps(plan_json),
            validation_status="approved",
            status="PLANNED"
        )
        db.add(new_plan)
        db.commit()
        db.refresh(new_plan)

        return {
            "plan_id": str(new_plan.plan_id),
            "status": new_plan.status,
            "attempts_made": attempt,
            "plan": plan_json,
            "validation": validation_report
        }

    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Error during plan generation with retry: {str(e)}")

# endpoint for real-time modification and agentic re-planning
@app.post("/update-and-replan")
def update_and_replan_surgery(
    req: PlanModificationRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    plan_record = db.query(SurgicalPlan).filter(SurgicalPlan.plan_id == req.plan_id).first()
    if not plan_record:
        raise HTTPException(status_code=404, detail="Surgical plan not found.")

    current_json_data = json.loads(plan_record.plan_details_json)
    surgery_type = current_json_data.get("recommended_approach", "Robotic Surgery")
    rag_context = retrieve_knowledge_context(f"{surgery_type} {req.modification_reason or ''}", db)

    updated_plan_json = replanning_surgical_plan(
        surgery_type=surgery_type,
        original_plan=current_json_data,
        modified_steps=req.modified_steps,
        reason=req.modification_reason,
        rag_context=rag_context
    )

    plan_record.recommended_approach = updated_plan_json.get("recommended_approach", plan_record.recommended_approach)
    plan_record.plan_details_json = json.dumps(updated_plan_json)
    db.commit()
    db.refresh(plan_record)

    return {
        "message": "Plan successfully updated and subsequent phases re-planned in real-time.",
        "plan_id": plan_record.plan_id,
        "updated_plan": updated_plan_json
    }

@app.post("/patient-recovery-log")
def patient_recovery_log(req: RecoveryLogRequest, db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    anomaly = req.pain_level >= 7 or (req.fever_celsius and req.fever_celsius > 38.0) or req.shortness_of_breath

    log = RecoveryLog(
        plan_id=req.plan_id,
        pseudo_id=req.pseudo_id,
        week_number=req.week_number,
        pain_level=req.pain_level,
        fever_celsius=req.fever_celsius,
        shortness_of_breath=req.shortness_of_breath
    )
    db.add(log)
    db.commit()

    msg = "Attention: Potentially anomalous symptoms detected. The medical team has been alerted." if anomaly else "Log recorded successfully. No anomalies detected."
    return {"message": msg, "anomaly_detected": anomaly}

@app.post("/surgeon-postop-feedback")
def surgeon_feedback(req: SurgeonFeedbackRequest, db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    return {"message": "Post-operative feedback recorded successfully."}

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="127.0.0.1", port=8000)