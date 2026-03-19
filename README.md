# 🚀 PrepSync | AI-Powered Placement Preparation Platform


PrepSync is a comprehensive, mobile-first application designed to streamline campus placement preparation for engineering students. Built with a modern microservices architecture, it leverages advanced Large Language Models (LLMs) to provide real-time, personalized career coaching and assessment.


---

## ✨ Core Features

* **🤖 AI Career Coach:** A strictly engineered, context-aware chatbot powered by LLaMA via the Groq API, designed exclusively to answer career, interview, and placement-related queries.
* **📄 Smart Resume Analyzer:** Upload a PDF resume for instant AI-driven feedback, formatting checks, and optimization suggestions.
* **🎯 Mock Interview Simulator:** Dynamic, behavioral, and technical interview scenarios to practice real-world responses.
* **🧠 Aptitude Engine:** Interactive scrolling aptitude tests covering quantitative, logical, and verbal reasoning.
* **🔐 Secure Authentication:** Seamless Google Sign-In and email/password authentication handled securely via Firebase.
* **🌙 Modern UI/UX:** A sleek, fully responsive dark-themed interface built natively in Flutter.

---

## 🛠️ Technical Architecture

### Frontend (Mobile App)
* **Framework:** Flutter / Dart
* **State Management:** Provider / setState
* **Local Storage:** Shared Preferences (Session handling)
* **Design:** Custom dark-theme gradient UI with Google Fonts integration.

### Backend (Cloud API)
* **Framework:** Python / Flask
* **Hosting:** Render (Cloud deployment with active pinging for zero cold-starts)
* **AI Integration:** Groq API (Prompt-engineered LLaMA model)
* **Data Processing:** Native PDF parsing and JSON formatting.



