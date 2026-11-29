# Cloud Computing Training Labs

> **A beginner-friendly journey from traditional programming to cloud-native development**

[![GitHub](https://img.shields.io/badge/GitHub-Repository-blue?logo=github)](https://github.com/gattil/Cloud-Computing-Training-Labs)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Python](https://img.shields.io/badge/Python-3.12-blue?logo=python)](https://python.org)
[![AWS](https://img.shields.io/badge/AWS-Lambda-orange?logo=amazon-aws)](https://aws.amazon.com/lambda/)
[![Docker](https://img.shields.io/badge/Docker-containers-2496ED?logo=docker)](https://docs.docker.com/)

## 🎯 Who This Is For

**Perfect if you are:**
- A life-science student who wants to run code in the cloud
- Someone with a little Python experience, or none at all
- Curious about serverless functions, containers and web services
- New to AWS Lambda, Docker, or Flask

**No prior cloud experience required!** We start from the basics and build up step by step.

---

## 📚 What You'll Learn

This training goes step by step from plain Python to cloud services. First you learn how cloud functions work with AWS Lambda: your code runs without a server you manage. Then you build a small web service with Flask. Next you pack it in a Docker container, so it runs the same everywhere. Finally you run that container on AWS Lambda with a public URL that anyone can call.

### Core Concepts Covered

| Concept | Traditional Approach | Cloud Approach | Benefits |
|---------|---------------------|----------------|----------|
| **Function Execution** | Run on your server | AWS Lambda function | No server management, pay per use |
| **Web Services** | Deploy to a server | Container on AWS Lambda with a public URL | Auto-scaling, runs anywhere |
| **Dependencies** | Install on server | Docker containers | Consistent environments |
| **Scaling** | Manual server setup | Automatic | Handle traffic spikes effortlessly |

---

## 🚀 Getting started in class

You do not install anything. You do not need your own AWS account.

1. Open the **course portal** (the URL is given in class). Sign in with any email, register, and enter the **class code**.
2. Click **Open AWS workspace**. This opens **AWS CloudShell**: a terminal in your browser, already signed in to AWS, in region eu-west-1. Python, git, Docker, the AWS CLI and the SAM CLI are already installed.
3. In CloudShell, get the code:
   ```bash
   git clone https://github.com/gattil/Cloud-Computing-Training-Labs.git && cd Cloud-Computing-Training-Labs/"Day 1"
   ```
4. Start with Lab 1:
   ```bash
   cd "Lab 1 - AWS Lambda functions"
   ```

**Good to know:**
- You are a **seat** (for example `s07`). Everything you deploy gets your seat as a prefix automatically. You never type it.
- **Open AWS console** in the portal opens the AWS website, for looking around.
- Already signed in to another AWS account in the same browser? Use a private (incognito) window.
- For security, a session lasts 1 hour. Click the portal button again to get back in. Your files in CloudShell are kept.

### Working on your own laptop instead

The local parts also work on your laptop with Python 3.12: the pytest tests in Lab 1 and running Flask in Lab 2 (`pip install -r requirements.txt`, then `pytest ...` or `python main.py`). Deploying to AWS needs the course workspace, so use the portal for that.

---

## 🗂️ Lab Structure

### Day 1: From Functions to Services

<details>
<summary><strong>Lab 1: AWS Lambda Functions</strong></summary>

**What you'll build:** A DNA sequence analyzer that counts nucleotides (A, C, G, T), deployed as a Lambda function

**Technologies:**
- ![AWS Lambda](https://img.shields.io/badge/AWS-Lambda-FF9900?logo=amazon-aws&logoColor=white)
- ![Python](https://img.shields.io/badge/Python-3776AB?logo=python&logoColor=white)
- ![pytest](https://img.shields.io/badge/pytest-0A9EDC?logo=pytest&logoColor=white)

**Key Learning:**
- Serverless computing fundamentals
- Event-driven programming
- Testing (pytest, SAM CLI) and deploying with `./deploy.sh`
- Understanding the `event` object

**Real-world analogy:** Like having a specialist consultant who only works when you call them

📁 **Location:** [`Day 1/Lab 1 - AWS Lambda functions/`](Day%201/Lab%201%20-%20AWS%20Lambda%20functions/)

</details>

<details>
<summary><strong>Lab 2: Containerized Web Service</strong></summary>

**What you'll build:** The same DNA analyzer, as a web service in a container, with a public URL on AWS Lambda

**Technologies:**
- ![Flask](https://img.shields.io/badge/Flask-000000?logo=flask&logoColor=white)
- ![Docker](https://img.shields.io/badge/Docker-2496ED?logo=docker&logoColor=white)
- ![AWS Lambda](https://img.shields.io/badge/AWS-Lambda-FF9900?logo=amazon-aws&logoColor=white)

**Key Learning:**
- Web services vs functions
- REST API development with Flask
- Containerization with Docker
- Running a container on AWS Lambda with a public URL

**Real-world analogy:** Like a small shop with several counters, packed in a shipping container that can be set down anywhere

📁 **Location:** [`Day 1/Lab 2 - Containerized web service/`](Day%201/Lab%202%20-%20Containerized%20web%20service/)

</details>

### Day 2: Data Analysis Notebooks

On Day 2 you work in **Google Colab** notebooks, with your own Google account. Click a link to open the notebook in Colab. Each lab has a **Guided** notebook (step by step) and an **Open-Ended** notebook (more freedom).

| Lab | Guided | Open-Ended |
|-----|--------|------------|
| Lab 1 | [Open in Colab](https://colab.research.google.com/github/gattil/Cloud-Computing-Training-Labs/blob/main/Day%202/Lab1_Guided_Notebook.ipynb) | [Open in Colab](https://colab.research.google.com/github/gattil/Cloud-Computing-Training-Labs/blob/main/Day%202/Lab1_OpenEnded_Notebook.ipynb) |
| Lab 2 | [Open in Colab](https://colab.research.google.com/github/gattil/Cloud-Computing-Training-Labs/blob/main/Day%202/Lab2_Guided_Notebook.ipynb) | [Open in Colab](https://colab.research.google.com/github/gattil/Cloud-Computing-Training-Labs/blob/main/Day%202/Lab2_OpenEnded_Notebook.ipynb) |
| Lab 3 | [Open in Colab](https://colab.research.google.com/github/gattil/Cloud-Computing-Training-Labs/blob/main/Day%202/Lab3_Guided_Notebook.ipynb) | [Open in Colab](https://colab.research.google.com/github/gattil/Cloud-Computing-Training-Labs/blob/main/Day%202/Lab3_OpenEnded_Notebook.ipynb) |

📁 **Location:** [`Day 2/`](Day%202/)

---

## 🎓 Learning Path

### For Complete Beginners

Start with the Lab 1 README. It explains how serverless functions work. Run the tests in CloudShell. Change the input in `event.json` and see how the result changes. Then deploy your function with `./deploy.sh` and call it in the cloud.

Next, read the Lab 2 README. It explains web services and how they differ from functions. Run the Flask app in CloudShell and test it with curl. Then deploy it with `./deploy.sh` and call your public URL. Change the code, deploy again, and see your change live.

### For Experienced Developers

Compare the two labs: the same logic as a Lambda handler (Lab 1) and as a Flask app in a container (Lab 2), both on Lambda. Read the `template.yaml` and `deploy.sh` in each folder to see how they are deployed. Look at the Lambda Web Adapter line in the Lab 2 Dockerfile. Then explore the AWS console: logs, metrics and permissions of your functions.

---

## 🔍 Key Differences Explained

### Function vs Containerized Service: When to Use What?

Both labs run on AWS Lambda. The difference is what you hand over: a function, or a whole web app in a container.

<table>
<tr>
<th>Scenario</th>
<th>🔧 Function (Lab 1)</th>
<th>🌐 Containerized service (Lab 2)</th>
<th>💡 Recommendation</th>
</tr>
<tr>
<td><strong>Simple data processing</strong></td>
<td>✅ Perfect fit</td>
<td>⚠️ More setup than needed</td>
<td>Use a function</td>
</tr>
<tr>
<td><strong>Web API with multiple endpoints</strong></td>
<td>⚠️ One handler, or several functions</td>
<td>✅ One app with many routes</td>
<td>Use a containerized service</td>
</tr>
<tr>
<td><strong>Event-driven processing</strong></td>
<td>✅ Native integration</td>
<td>⚠️ Needs an HTTP request</td>
<td>Use a function</td>
</tr>
<tr>
<td><strong>Existing web application</strong></td>
<td>❌ Requires rewriting</td>
<td>✅ Containerize and deploy</td>
<td>Use a containerized service</td>
</tr>
<tr>
<td><strong>Move to another cloud later</strong></td>
<td>⚠️ Code written for Lambda</td>
<td>✅ Same image runs anywhere Docker runs</td>
<td>Use a containerized service</td>
</tr>
</table>

The same container could also run on **Google Cloud Run** or **Amazon ECS**. ECS is the choice for services that must always be on, or jobs longer than Lambda's 15-minute limit.

---

## 🛠️ Testing Strategies

Each lab offers several ways to test, from simple to realistic. Start with local tests in CloudShell: run Python directly, or run the automated tests with pytest. Next, test closer to the real thing: run the container with Docker, call the web service with curl, or simulate Lambda with `sam local invoke`. Finally, deploy to AWS with `./deploy.sh` and call your function or your public URL in the cloud. The AWS console shows the logs and metrics of every run.

---

## 📖 Documentation Features

Our documentation is made for learning, not just as a reference. We use diagrams to show how the parts fit together, step-by-step flows to show how data moves, and code examples that explain what each part does and why.

We use real-world analogies to make cloud ideas easier to grasp. Every piece of code is explained step by step, and we point out common mistakes and how to avoid them.

Each lab has exercises with clear expected outputs, so you know you are on the right track, and a troubleshooting section for common problems.

---

## 🤝 Contributing

We welcome contributions! Here's how you can help:

<details>
<summary>Ways to Contribute</summary>

### 📝 Documentation
- Fix typos or unclear explanations
- Add more real-world examples
- Translate to other languages

### 💻 Code
- Add new labs or exercises
- Improve existing implementations

### 🐛 Issues
- Report bugs or unclear instructions
- Suggest improvements
- Share your learning experience

</details>

### Contribution Guidelines

1. **Fork** the repository
2. **Create** a feature branch (`git checkout -b feature/amazing-improvement`)
3. **Commit** your changes (`git commit -m 'Add amazing improvement'`)
4. **Push** to the branch (`git push origin feature/amazing-improvement`)
5. **Open** a Pull Request

---

## 🆘 Getting Help

### Documentation
- Each lab has a detailed README
- Code is heavily commented for learning
- Troubleshooting sections for common issues
- In class: ask the teacher

### Community Support
- [GitHub Issues](https://github.com/gattil/Cloud-Computing-Training-Labs/issues) for bugs and questions

### External Resources
- [AWS Lambda Documentation](https://docs.aws.amazon.com/lambda/)
- [AWS CloudShell Documentation](https://docs.aws.amazon.com/cloudshell/)
- [Flask Documentation](https://flask.palletsprojects.com/)
- [Docker Documentation](https://docs.docker.com/)
- [Google Colab](https://colab.research.google.com/)

---

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

---

<div align="center">

### Ready to start your cloud journey? 🚀

[**Begin with Lab 1**](Day%201/Lab%201%20-%20AWS%20Lambda%20functions/) | [**Jump to Lab 2**](Day%201/Lab%202%20-%20Containerized%20web%20service/) | [**Day 2 notebooks**](#day-2-data-analysis-notebooks) | [**View All Labs**](#-lab-structure)

---

**⭐ If this helped you, please star the repository to help others find it!**

</div>
