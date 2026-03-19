import os
import requests
import json
import traceback
import datetime
import random
from pypdf import PdfReader
from flask import Flask, request, jsonify
from flask_sqlalchemy import SQLAlchemy
from flask_cors import CORS
from groq import Groq 
from dotenv import load_dotenv

# --- App Setup ---
load_dotenv()
app = Flask(__name__)
basedir = os.path.abspath(os.path.dirname(__file__))

# --- IMPLEMENTED: CLOUD DATABASE LOGIC ---
# It will use a Cloud DB if available, otherwise it falls back to local SQLite!
db_url = os.getenv("DATABASE_URL", "sqlite:///" + os.path.join(basedir, "database.db"))
# Fix for Render.com PostgreSQL URLs
if db_url.startswith("postgres://"):
    db_url = db_url.replace("postgres://", "postgresql://", 1)

app.config['SQLALCHEMY_DATABASE_URI'] = db_url
app.config['SQLALCHEMY_TRACK_MODIFICATIONS'] = False

db = SQLAlchemy(app)
CORS(app)

# --- CONFIGURATION ---
API_KEY = os.getenv("GROQ_API_KEY")
client = Groq(api_key=API_KEY)

# --- Database Models ---
class User(db.Model):
    id = db.Column(db.Integer, primary_key=True)
    email = db.Column(db.String(120), unique=True, nullable=False)
    password = db.Column(db.String(80), nullable=True) 
    profile = db.relationship('Profile', backref='user', uselist=False)
    comm_history = db.relationship('CommunicationHistory', backref='user', lazy=True)
    aptitude_history = db.relationship('AptitudeSession', backref='user', lazy=True)

class Profile(db.Model):
    id = db.Column(db.Integer, primary_key=True)
    name = db.Column(db.String(80), nullable=False)
    headline = db.Column(db.String(120), nullable=True)
    education = db.Column(db.String(120), nullable=True)
    university = db.Column(db.String(120), nullable=True)
    graduation_year = db.Column(db.String(4), nullable=True)
    city = db.Column(db.String(80), nullable=True)
    role_preference = db.Column(db.String(120), nullable=True)
    skills = db.Column(db.Text, nullable=True)
    resume_score = db.Column(db.Integer, default=0)
    interview_score = db.Column(db.Integer, default=0)
    comm_score = db.Column(db.Integer, default=0)
    aptitude_score = db.Column(db.Integer, default=0)
    user_id = db.Column(db.Integer, db.ForeignKey('user.id'), nullable=False, unique=True)

class CommunicationHistory(db.Model):
    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(db.Integer, db.ForeignKey('user.id'), nullable=False)
    score = db.Column(db.Integer, nullable=False)
    date = db.Column(db.String(20), nullable=False)
    time = db.Column(db.String(20), nullable=False)

class AptitudeSession(db.Model):
    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(db.Integer, db.ForeignKey('user.id'), nullable=False)
    topic = db.Column(db.String(50), nullable=False)
    difficulty = db.Column(db.String(20), nullable=False)
    score = db.Column(db.Float, nullable=False) 
    total_questions = db.Column(db.Integer, nullable=False)
    date = db.Column(db.String(20), nullable=False)

# --- MODULE 1: WORKPLACE COMMUNICATION ---
@app.route('/api/generate-scenarios', methods=['GET'])
def generate_scenarios():
    environments = ["a remote tech startup", "a strict corporate legacy enterprise", "a fast-paced agile development team", "an agency with demanding external clients"]
    env = random.choice(environments)
    
    prompt = (
        f"Generate 5 highly unique and challenging workplace communication scenarios for a Software Engineer working in {env}. "
        "Do NOT use standard or generic examples. Make them highly specific to this environment. "
        "Return ONLY a JSON object with a key 'scenarios'. "
        "The value must be a LIST of objects. "
        "Each object must have exactly these keys with simple STRING values: "
        "'title' (string), 'description' (string), 'type' (string: strictly 'email' or 'chat'). "
        "Ensure at least 2 are 'email' type."
    )
    
    try:
        completion = client.chat.completions.create(
            messages=[{"role": "user", "content": prompt}],
            model="llama-3.3-70b-versatile",
            response_format={"type": "json_object"}
        )
        return jsonify(json.loads(completion.choices[0].message.content))
    except Exception as e:
        traceback.print_exc()
        return jsonify({
            "scenarios": [
                {"title": "Missed Deadline", "description": "You realized you won't meet the project deadline. Notify your lead.", "type": "email"},
                {"title": "Quick Update", "description": "Update your team on the bug fix progress via Slack.", "type": "chat"},
                {"title": "Salary Negotiation", "description": "Request a salary review based on performance.", "type": "email"},
                {"title": "Client Feedback", "description": "A client reported an issue. Reply to them professionally.", "type": "email"},
                {"title": "Team Lunch", "description": "Coordinate a team lunch timing in the group chat.", "type": "chat"}
            ]
        })

@app.route('/api/analyze-tone', methods=['POST'])
def analyze_tone():
    data = request.get_json()
    text = data.get('text', '')
    
    prompt = (
        f"Analyze the tone of this message: \"{text}\". "
        f"Return ONLY a JSON object: {{'tone': 'Professional/Aggressive/Passive/Friendly', 'color': 'Green/Red/Yellow/Blue'}}"
    )
    
    try:
        completion = client.chat.completions.create(
            messages=[{"role": "user", "content": prompt}],
            model="llama-3.3-70b-versatile",
            response_format={"type": "json_object"}
        )
        return jsonify(json.loads(completion.choices[0].message.content))
    except Exception as e:
        traceback.print_exc()
        return jsonify({"error": str(e)}), 500

@app.route('/api/analyze-communication', methods=['POST'])
def analyze_communication():
    data = request.get_json()
    user_id = data.get('user_id')
    is_final = data.get('is_final', False)

    if is_final:
        avg_score = data.get('session_average', 0)
        final_score_100 = int(avg_score * 10) 
        
        now = datetime.datetime.now()
        new_history = CommunicationHistory(
            user_id=user_id,
            score=final_score_100,
            date=now.strftime("%Y-%m-%d"),
            time=now.strftime("%H:%M")
        )
        db.session.add(new_history)
        
        profile = Profile.query.filter_by(user_id=user_id).first()
        if profile:
            profile.comm_score = final_score_100
        
        db.session.commit()
        return jsonify({"message": "Saved successfully"})

    scenario = data.get('scenario_title')
    response = data.get('user_response')
    
    prompt = (
        f"Scenario: {scenario}\n"
        f"User Response: \"{response}\"\n\n"
        f"Act as a Communication Coach. Grade this response (1-10) on professionalism.\n"
        f"Return ONLY JSON with these exact keys: 'score' (integer), 'feedback' (string), 'better_version' (string)."
    )

    try:
        completion = client.chat.completions.create(
            messages=[{"role": "user", "content": prompt}],
            model="llama-3.3-70b-versatile",
            response_format={"type": "json_object"}
        )
        return jsonify(json.loads(completion.choices[0].message.content))
    except Exception as e:
        traceback.print_exc()
        return jsonify({"error": str(e)}), 500

@app.route('/api/communication-history/<int:user_id>', methods=['GET'])
def communication_history(user_id):
    history = CommunicationHistory.query.filter_by(user_id=user_id).order_by(CommunicationHistory.id.desc()).limit(5).all()
    result = []
    for h in history:
        result.append({
            "score": h.score,
            "date": h.date,
            "time": h.time
        })
    return jsonify(result)

# --- MODULE 2: INTERVIEW SIMULATOR ---
@app.route('/api/interview', methods=['POST'])
def interview():
    data = request.get_json()
    user_message = data.get('message', '').strip()
    interview_type = data.get('type', 'HR') 
    target_role = data.get('role', 'Software Engineer') 
    q_count = data.get('q_count', 0)
    history = data.get('history', [])

    if q_count > 0 and not user_message:
        return jsonify({
            "reply": "I couldn't hear you. Please provide an answer.",
            "q_count": q_count, 
            "is_finished": False
        })

    if q_count == 0 and not user_message:
        validation_prompt = f"Is '{target_role}' a valid corporate job? Answer YES or NO."
        try:
            check = client.chat.completions.create(
                messages=[{"role": "user", "content": validation_prompt}],
                model="llama-3.3-70b-versatile"
            )
            if "NO" in check.choices[0].message.content.upper():
                return jsonify({"reply": "Invalid role.", "q_count": 0, "is_finished": True, "error_flag": True})
        except: pass

    if q_count >= 10:
        system_prompt = "Interview finished. Give closing statement."
        is_finished = True
    else:
        is_finished = False
        random_seed = random.randint(1, 100000) 
        
        hr_themes = ["conflict resolution", "leadership and ownership", "adaptability to change", "time management under pressure", "handling failure or mistakes"]
        tech_themes = ["system design and scalability", "debugging complex issues", "optimizing code performance", "database architecture", "API design and security"]
        theme = random.choice(hr_themes) if interview_type == 'HR' else random.choice(tech_themes)

        if interview_type == 'HR':
            system_prompt = (
                f"You are an HR Manager for '{target_role}'. Question {q_count + 1} of 10. "
                f"Ask a behavioral question specifically focusing on {theme}. "
                f"Keep it under 40 words. Do NOT repeat previous questions. "
                f"Seed: {random_seed} (ensure highly unique questions per session)." 
            )
        else:
            system_prompt = (
                f"You are a Tech Lead for '{target_role}'. Question {q_count + 1} of 10. "
                f"Ask a technical or architectural question specifically focusing on {theme}. "
                f"Keep it under 40 words. Do NOT repeat previous questions. "
                f"Seed: {random_seed} (ensure highly unique questions per session)." 
            )

    try:
        messages = [{"role": "system", "content": system_prompt}]
        for msg in history[-10:]: messages.append(msg)
        if user_message: messages.append({"role": "user", "content": user_message})
        
        completion = client.chat.completions.create(
            messages=messages, model="llama-3.3-70b-versatile", temperature=0.8
        )
        ai_reply = completion.choices[0].message.content
        next_q = q_count + 1 if not is_finished else 10
        return jsonify({"reply": ai_reply, "q_count": next_q, "is_finished": is_finished})

    except Exception as e:
        traceback.print_exc()
        return jsonify({"error": str(e)}), 500

@app.route('/api/evaluate-interview', methods=['POST'])
def evaluate_interview():
    data = request.get_json()
    history = data.get('history', [])
    user_id = data.get('user_id')
    target_role = data.get('role', 'Candidate')
    
    user_responses = [m for m in history if m['role'] == 'user']
    response_count = len(user_responses)

    transcript = "".join([f"{msg['role']}: {msg['content']}\n" for msg in history])

    judge_prompt = (
        f"Act as a strict Corporate Hiring Manager. Review this transcript for a '{target_role}' position.\n"
        f"TRANSCRIPT:\n{transcript}\n\n"
        f"CRITICAL EVALUATION RULES:\n"
        f"1. There are 10 questions total. The candidate provided {response_count} answers.\n"
        f"2. If {response_count} is 0: The score MUST be 0 and decision MUST be 'Reject'.\n"
        f"3. If {response_count} is less than 5: This is an incomplete interview. The score MUST NOT exceed 30 and decision MUST be 'Reject'.\n"
        f"4. Be very critical. Do not give 'Hired' unless the answers are professional and relevant.\n"
        f"Return ONLY JSON: {{'score': integer, 'decision': 'Hire'/'Reject', 'feedback': 'string'}}"
    )
    
    try:
        completion = client.chat.completions.create(
            messages=[{"role": "user", "content": judge_prompt}],
            model="llama-3.3-70b-versatile", response_format={"type": "json_object"}
        )
        result_data = json.loads(completion.choices[0].message.content)
        
        if response_count < 3:
            result_data['score'] = min(result_data['score'], 15)
            result_data['decision'] = "Reject"
            result_data['feedback'] = "Interview abandoned. Not enough data to evaluate performance."

        if user_id:
            profile = Profile.query.filter_by(user_id=user_id).first()
            if profile:
                profile.interview_score = result_data.get('score', 0)
                db.session.commit()
        return jsonify(result_data)
    except Exception as e:
        traceback.print_exc()
        return jsonify({"error": str(e)}), 500

# --- MODULE 3: APTITUDE TEST GENERATOR ---
@app.route('/api/generate-aptitude', methods=['POST'])
def generate_aptitude():
    data = request.get_json()
    category = data.get('category', 'General') 
    topic = data.get('topic', 'Logical Reasoning')
    difficulty = data.get('difficulty', 'Intermediate')
    random_seed = random.randint(1, 100000)
    
    sub_topics = ["advanced edge cases", "real-world application", "tricky logic variations", "unconventional problem solving", "complex data interpretation"]
    sub = random.choice(sub_topics)
    
    prompt = (
        f"Generate 10 highly unique MCQs for '{topic}' ({category}) focusing on {sub}. "
        f"Difficulty: {difficulty}. Do NOT use standard, overused, or generic questions. "
        f"Seed: {random_seed}. Ensure complete variety in mathematical concepts or logic patterns.\n"
        f"JSON Format: {{'questions': [{{'question': '...', 'options': ['A','B','C','D'], 'correct_index': 0, 'explanation': '...', 'hint': '...'}}]}}"
    )

    try:
        completion = client.chat.completions.create(
            messages=[{"role": "user", "content": prompt}],
            model="llama-3.3-70b-versatile", temperature=0.9, response_format={"type": "json_object"}
        )
        return jsonify(json.loads(completion.choices[0].message.content))
    except Exception as e:
        traceback.print_exc()
        return jsonify({"error": str(e)}), 500

@app.route('/api/save-aptitude-score', methods=['POST'])
def save_aptitude_score():
    data = request.get_json()
    user_id = data.get('user_id')
    score = data.get('score')
    total = data.get('total')
    try:
        now = datetime.datetime.now()
        db.session.add(AptitudeSession(
            user_id=user_id, topic=data.get('topic'), difficulty=data.get('difficulty'),
            score=score, total_questions=total, date=now.strftime("%Y-%m-%d")
        ))
        
        profile = Profile.query.filter_by(user_id=user_id).first()
        if profile:
            percentage = int((score / total) * 100)
            profile.aptitude_score = percentage
        db.session.commit()
        return jsonify({"message": "Score saved"})
    except Exception as e: 
        traceback.print_exc()
        return jsonify({"error": str(e)}), 500

# --- MODULE 4: RESUME ANALYZER ---
@app.route('/api/analyze-resume', methods=['POST'])
def analyze_resume():
    if 'resume' not in request.files: return jsonify({"error": "No file"}), 400
    file = request.files['resume']
    target_role = request.form.get('role', 'Engineer')
    user_id = request.form.get('user_id')
    
    try:
        reader = PdfReader(file)
        text = ""
        for page in reader.pages:
            extracted = page.extract_text()
            if extracted: text += extracted
        
        if not text or len(text) < 50:
            return jsonify({"error": "Could not read text. Is this a scanned image? Please use a text PDF."}), 400

        prompt = (
            f"Act as an ATS. Analyze this resume for the role: {target_role}.\n"
            f"Resume Text: {text[:10000]}...\n"
            f"Return ONLY a JSON object with this exact format:\n"
            f"{{\n"
            f'  "score": 85,\n'
            f'  "strengths": ["Strong React skills", "Good project experience"],\n'
            f'  "improvements": ["Missing AWS knowledge", "Add more action verbs"]\n'
            f"}}"
        )
        
        completion = client.chat.completions.create(
            messages=[{"role": "user", "content": prompt}],
            model="llama-3.3-70b-versatile",
            response_format={"type": "json_object"}
        )
        
        data = json.loads(completion.choices[0].message.content)
        
        if user_id:
            profile = Profile.query.filter_by(user_id=user_id).first()
            if profile: 
                profile.resume_score = data.get('score', 0)
                db.session.commit()
        return jsonify(data)
    except Exception as e:
        traceback.print_exc()
        return jsonify({"error": str(e)}), 500

# --- MODULE 5: CHATBOT ---
@app.route('/api/chat', methods=['POST'])
def chat():
    data = request.get_json()
    
    # NEW STRICT INSTRUCTIONS FOR THE COACH
    system_prompt = (
        "You are PrepSync AI, a professional Career Coach and Interview Prep Assistant for Software Engineers. "
        "You MUST ONLY answer questions related to tech careers, coding, software engineering, resumes, interviews, and professional development. "
        "If the user asks about ANY other topic (like cooking, baking, politics, sports, general knowledge, etc.), politely decline and remind them you are a career coach. "
        "Keep responses concise, helpful, and highly professional."
    )
    
    try:
        completion = client.chat.completions.create(
            messages=[
                {"role": "system", "content": system_prompt}, 
                {"role": "user", "content": data.get('message')}
            ],
            model="llama-3.3-70b-versatile"
        )
        return jsonify({"reply": completion.choices[0].message.content})
    except Exception as e:
        traceback.print_exc()
        return jsonify({"error": str(e)}), 500

# --- AUTH ROUTES ---
@app.route('/api/register', methods=['POST'])
def register():
    data = request.get_json()
    if User.query.filter_by(email=data['email']).first(): return jsonify({"message": "Exists"}), 409
    new_user = User(email=data['email'], password=data['password'])
    db.session.add(new_user)
    db.session.commit()
    return jsonify({"user_id": new_user.id}), 201

@app.route('/api/login', methods=['POST'])
def login():
    data = request.get_json()
    user = User.query.filter_by(email=data['email']).first()
    if user and user.password == data['password']: return jsonify({"user_id": user.id, "profile_exists": user.profile is not None}), 200
    return jsonify({"message": "Invalid"}), 401

@app.route('/api/google-auth', methods=['POST'])
def google_auth():
    data = request.get_json()
    email = data.get('email')
    user = User.query.filter_by(email=email).first()
    if not user:
        user = User(email=email)
        db.session.add(user)
        db.session.commit()
    return jsonify({"user_id": user.id, "profile_exists": user.profile is not None}), 200

@app.route('/api/create-profile', methods=['POST'])
def create_profile():
    data = request.get_json()
    new_profile = Profile(
        user_id=data.get('user_id'), name=data.get('name'), headline=data.get('headline'),
        education=data.get('education'), university=data.get('university'),
        graduation_year=data.get('graduation_year'), city=data.get('city'),
        role_preference=data.get('role_preference'), skills=data.get('skills'),
        resume_score=0, interview_score=0, comm_score=0, aptitude_score=0
    )
    db.session.add(new_profile)
    db.session.commit()
    return jsonify({"message": "Created"}), 201

@app.route('/api/profile/<int:user_id>', methods=['GET'])
def get_profile(user_id):
    user = db.session.get(User, user_id)
    if not user or not user.profile: return jsonify({"message": "Not found"}), 404
    p = user.profile
    return jsonify({
        "name": p.name,
        "headline": p.headline,
        "skills": p.skills,
        "city": p.city,
        "education": p.education
    })

@app.route('/api/update-profile', methods=['POST'])
def update_profile():
    data = request.get_json()
    user_id = data.get('user_id')
    
    try:
        profile = Profile.query.filter_by(user_id=user_id).first()
        if not profile:
            profile = Profile(user_id=user_id, name=data.get('name', 'User'))
            db.session.add(profile)
            db.session.commit()

        if 'name' in data: profile.name = data['name']
        if 'headline' in data: profile.headline = data['headline']
        if 'skills' in data: profile.skills = data['skills']
        if 'city' in data: profile.city = data['city']
        if 'education' in data: profile.education = data['education']
        
        db.session.commit()
        return jsonify({"message": "Profile updated successfully"})
        
    except Exception as e:
        traceback.print_exc()
        return jsonify({"error": str(e)}), 500

@app.route('/api/performance/<int:user_id>', methods=['GET'])
def get_performance(user_id):
    profile = Profile.query.filter_by(user_id=user_id).first()
    return jsonify({
        "resume_score": profile.resume_score if profile else 0,
        "aptitude_avg": profile.aptitude_score if profile else 0, 
        "interview_avg": profile.interview_score if profile else 0,
        "communication_avg": profile.comm_score if profile else 0
    }), 200

@app.route('/api/activity-history/<int:user_id>', methods=['GET'])
def activity_history(user_id):
    try:
        comm_history = CommunicationHistory.query.filter_by(user_id=user_id).all()
        apt_history = AptitudeSession.query.filter_by(user_id=user_id).all()
        dates = [{"date": c.date} for c in comm_history] + [{"date": a.date} for a in apt_history]
        return jsonify(dates)
    except Exception as e:
        traceback.print_exc()
        return jsonify({"error": str(e)}), 500

# --- ADDED: Force Gunicorn to create Cloud DB tables ---
with app.app_context():
    db.create_all()

if __name__ == '__main__':
    print("\n--- PrepSync Backend Running ---")
    app.run(host='0.0.0.0', port=5000, debug=True)