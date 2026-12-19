import uuid
from datetime import datetime
from sqlalchemy import Column, String, Float, Integer, Boolean, ForeignKey, Text, DateTime, create_engine
from sqlalchemy.ext.declarative import declarative_base
from sqlalchemy.orm import sessionmaker

DATABASE_URL = "sqlite:///./robotic_surgery.db"

engine = create_engine(DATABASE_URL, connect_args={"check_same_thread": False})
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
Base = declarative_base()


class User(Base):
    __tablename__ = "users"

    user_id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    username = Column(String, unique=True, index=True)
    password_hash = Column(String)
    role = Column(String)  # 'patient' o 'surgeon'
    first_name = Column(String)
    last_name = Column(String)


class PendingExam(Base):
    __tablename__ = "pending_exams"

    id = Column(Integer, primary_key=True, index=True)
    pseudo_id = Column(String, index=True, nullable=False)  # Corresponds to patient_id of the eHospital DB
    surgery_type = Column(String, nullable=False)          
    exam_name = Column(String, nullable=False)            
    status = Column(String, default="PENDING")             
    file_path = Column(String, nullable=True)             
    uploaded_by = Column(String, nullable=True)            
    created_at = Column(DateTime, default=datetime.utcnow)


class SurgicalPlan(Base):
    __tablename__ = "surgical_plans"

    plan_id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    pseudo_id = Column(String) 
    surgeon_id = Column(String, ForeignKey("users.user_id"), nullable=True)
    recommended_approach = Column(String)
    plan_details_json = Column(Text)
    validation_status = Column(String)
    status = Column(String, default="PLANNED")


class SurgeonPostOpFeedback(Base):
    __tablename__ = "surgeon_postop_feedbacks"

    feedback_id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    plan_id = Column(String, ForeignKey("surgical_plans.plan_id"))
    pseudo_id = Column(String)
    surgeon_id = Column(String, ForeignKey("users.user_id"))
    procedure_executed = Column(String)
    complications = Column(Text, nullable=True)
    outcome_rating = Column(String, nullable=True)
    surgeon_comments = Column(Text)


class PatientRecoveryLog(Base):
    __tablename__ = "patient_recovery_logs"

    log_id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    plan_id = Column(String, ForeignKey("surgical_plans.plan_id"))
    pseudo_id = Column(String)
    week_number = Column(Integer)
    pain_level = Column(Integer)
    fever_celsius = Column(Float, nullable=True)
    shortness_of_breath = Column(Boolean, default=False)
    anomaly_detected = Column(Boolean, default=False)
    status_flag = Column(String)


Base.metadata.create_all(bind=engine)


def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()