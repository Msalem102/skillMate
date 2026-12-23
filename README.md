# SkillMate

**A skill exchange platform for university students.**

SkillMate connects students within and across universities. Students can swap skills, earn and spend Skill Hours, agree on a price directly or help each other for free.

| | |
|---|---|
| **Student** | Mohamed Salem |
| **Student number** | 25058911 |
| **Team** | 16 |
| **Course** | Mobile Programming (MTM4681) |
| **University** | Yildiz Technical University, Mathematical Engineering |

---

## Project links

| | Link |
|---|---|
| Project report | [SkillMate mobile app report](docs/SkillMate-Report.pdf) |
| Project video | [Watch the SkillMate demo on Google Drive (5:50)](https://drive.google.com/file/d/1OFSpi0V_CjwtkjLH9Wu-OWNV6y5dUvFe/view?usp=sharing) |
| GitHub repository | [https://github.com/Msalem102/skillMate](https://github.com/Msalem102/skillMate) |
| Original design document | [SkillMate.pdf](SkillMate.pdf) |
| 🎨 Figma design file | [Open in Figma](https://www.figma.com/design/E1BksVDKVAWuAckNAB7wqC/skillmate.?node-id=0-1&t=LEIDCBv7QUZdTlRO-1) |
| ▶️ Interactive prototype | [Try the prototype](https://www.figma.com/proto/E1BksVDKVAWuAckNAB7wqC/skillmate.?node-id=20-763&p=f&t=CcT8ElqK9YkYtrmx-1&scaling=min-zoom&content-scaling=fixed&page-id=0%3A1&starting-point-node-id=20%3A739&show-proto-sidebar=1) |

---

## The problem

Students often rely on group chats, Instagram stories and word of mouth to find help. Someone who needs a poster for an event might never see a designer’s offer if they’re in different groups.

## The solution

SkillMate makes those skills visible. Each student has a profile that shows what they can do, with examples of their work and reviews. Students can choose from four ways to work together.

| Way to work | How it works |
|---|---|
| 🔁 **Swap** | Trade skills. *"I'll edit your video, you design my poster."* |
| 🕒 **Skill Hours** | Earn time by helping one student and spend it with another. |
| 💳 **Paid** | Pay a fair price that is shown upfront. |
| 🤝 **Free help** | Get help from students who want to give back. |

## Main features

- **Student profiles** show a name, department, year, skills, work examples and reviews. Students can add, change or remove their own photo in Edit profile. Hosted signup verifies an email address. University enrollment is self-reported.
- **Explore by category**: design, coding, photography, languages, tutoring and more
- **Requests and deals**: both students agree on what, when and how before work starts
- **Fair-swap check**: shows whether a swap is balanced in time and effort
- **Messages**: chat with the deal pinned in the conversation
- **Reviews**: build trust after each completed deal

## User journey

```
Find a skill  →  Compare helpers  →  Send a request  →  Agree on the deal  →  Work together  →  Review
```

## Design

The [Flutter walkthrough](docs/screens.md) shows the current interface. The Figma links above document the original concept.

| Element | Choice |
|---|---|
| Headings | Newsreader |
| Controls and body text | DM Sans |
| Light background and text | `#F9F7F2` and `#24231F` |
| Dark background and text | `#1E1E1D` and `#F7F4ED` |
| Accent | `#EF803A` |

Explore highlights a mutual swap when two students offer skills each other wants. **All skills** shows more information about each student. Use **Saved** to revisit bookmarks and **Offer** in Explore or Profile to publish a skill.

## Run the app

The [running guide](RUNNING.md) covers the local demo, development checks and project folders. The [hosting guide](docs/hosting.md) covers email confirmation and the hosted database.

## Testing status

The local demo passed on macOS with two independent browser sessions. The backend also passed on Linux ARM64 in Docker, with additional database checks on emulated Linux x64.

Three checks remain open for [this build](https://github.com/Msalem102/skillMate/commit/6f27320ae0d6ff20e70780442bd9f03d50ae30e8). These are gaps in test coverage.

- **Live Google sign-in** remains unverified. The local demo uses fictional accounts.
- **Native Windows setup** has not been tested on a Windows computer.
- **Two physical computers** have not been tested together against the same hosted backend. Separate local installations each have their own database.

---

*Mobile Programming (MTM4681), Team 16, Mohamed Salem, 25058911*
