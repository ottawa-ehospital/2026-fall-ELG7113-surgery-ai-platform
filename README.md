# 2026-fall-ELG7113-surgery-ai-platform

**Team**
- Akhila Mohanan Nair Sreekala Devi – 300570089
- Chiara Blanda – 300567746

AI-assisted surgical planning platform for robotic cardiac surgery. Surgeons generate, validate and edit step-by-step surgical plans with an LLM (OpenAI GPT-4o) grounded in a small knowledge base of guidelines; patients upload pre-operative exams and log their post-operative recovery.

- **Backend:** FastAPI + SQLAlchemy (SQLite), JWT authentication, OpenAI API
- **Frontend:** Flutter (run as a web app in Chrome)

## Project structure

```
robotic_surgery/
├── backend/
│   ├── main_api.py          # FastAPI application (the only backend entry point)
│   ├── knowledge_base/      # reference guideline files
│   └── ...                  # other modules (not imported by main_api.py)
├── frontend/
│   ├── lib/main.dart        # Flutter app (login, surgeon and patient dashboards)
│   └── pubspec.yaml         # Flutter dependencies
├── uploads/                 # uploaded exams and knowledge papers (created automatically)
├── surgical_platform.db     # SQLite database (created automatically on first run)
├── requirements.txt         # Python dependencies
└── README.md
```

## Requirements

- Python 3.10 or newer
- Flutter SDK (Dart 3.x) with Google Chrome installed
- An OpenAI API key (plan generation and validation call GPT-4o)
- Internet connection (OpenAI API and the course's external patient database)

## Setup (first time only)

### 1. Python dependencies

From the project root (`robotic_surgery/`):

```bash
python -m venv venv
source venv/bin/activate        # Windows: venv\Scripts\activate
pip install -r requirements.txt
```

### 2. Environment variables

Create a file named `.env` in the project root with:

```
OPENAI_API_KEY=your-openai-api-key
JWT_SECRET_KEY=any-long-random-string
```

`OPENAI_API_KEY` is required: the backend will not start without it. `JWT_SECRET_KEY` is optional (a default is used if it is missing). Do not commit or share the `.env` file.

### 3. Flutter dependencies

```bash
cd frontend
flutter pub get
```

## Running the application

Open two terminals.

**Terminal 1: backend** (from the project root `robotic_surgery/`)

```bash
uvicorn backend.main_api:app --reload
```

The API runs at http://127.0.0.1:8000 (interactive docs at http://127.0.0.1:8000/docs). Always start it from the project root: the database (`surgical_platform.db`) and the `uploads/` folder are resolved relative to the current directory. On first start the database tables are created and the default guidelines are added to the knowledge base.

**Terminal 2: frontend**

```bash
cd frontend
flutter run
```

When Flutter asks which device to use, choose **Chrome** (option 2 in the list; the number may differ on other machines). Alternatively run `flutter run -d chrome` directly.

The frontend expects the backend at `http://127.0.0.1:8000` (set in `frontend/lib/main.dart`, `baseUrl`), so the backend must be running before you log in.

## Using the app

On the login screen choose **Register**, pick a role (Patient or Surgeon) and create an account. Patients get a pseudonymous ID automatically.

- **Patient:** upload the required pre-operative exams (images) and submit weekly recovery logs (pain, fever, shortness of breath).
- **Surgeon:** enter the patient's pseudo ID and the surgery type, check the required exams, generate the AI surgical plan, edit steps and re-plan, and manage the knowledge base (upload papers or add URLs).

## Troubleshooting

| Problem | Solution |
|---|---|
| `openai.OpenAIError: The api_key client option must be set` | The `.env` file is missing or not in the folder you started uvicorn from. |
| `ModuleNotFoundError: No module named 'backend'` | You started uvicorn from inside `backend/`; run it from the project root. |
| Login fails or the app shows connection errors | Check that the backend is running on port 8000. |
| bcrypt / passlib errors on register or login | Make sure `bcrypt==4.0.1` is installed (`pip install -r requirements.txt`). |
| You want an empty database | Stop the backend and delete `surgical_platform.db`; it will be recreated on the next start. |
