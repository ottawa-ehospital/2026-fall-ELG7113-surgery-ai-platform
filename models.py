from sqlalchemy import Column, Integer, String, Text, ForeignKey
from robotic_surgery.database import Base

class User(Base):
    __tablename__ = "users"
    
    id = Column(Integer, primary_key=True, index=True)
    username = Column(String, unique=True, index=True)
    hashed_password = Column(String)
    role = Column(String, default="surgeon") 

class SurgeryPlan(Base):
    __tablename__ = "surgery_plans"
    
    id = Column(Integer, primary_key=True, index=True)
    patient_id = Column(Integer) # ID patient from eHospital db
    surgeon_id = Column(Integer, ForeignKey("users.id"))
    plan_details = Column(Text)
    status = Column(String, default="pending")