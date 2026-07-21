# Contributing to Absigami

## CODE OF CONDUCT

**The Absigami project adheres to the principle of Radical Honesty.**

**1. The Right to Fuck Off.**
Every contributor has the inalienable right to tell any other contributor (including the maintainer) to go fuck themselves if the code is shit, the idea is garbage, or just because.
*This is not an insult. This is social protocol debugging.*

**2. Mirror Response.**
If you get told to fuck off — **do not whine**.
You have entered a free speech zone. There are no moderators with banhammers for "toxicity" here.
Accept the criticism, send them back, or write better code.
*The offended go to /dev/null.*

**3. Code Over Talk.**
We don't give a fuck about your gender, race, religion, or sobriety level.
If your `pull request` compiles, passes tests, and works — we will merge it, even if you are an asshole.
If you are the nicest person alive but write shitcode — go fuck yourself (see p.1).

**4. No Censorship.**
Any attempt to introduce political correctness, tone policing, or moralizing will be punished by a permanent ban and public ridicule.
We are here for technology, not for hugs (that's what dakimakuras are for).

**5. License Compliance.**
This project is licensed under [GPL-3.0](LICENSE). Any code you contribute must be compatible with GPL-3.0. No exceptions.

**6. Build System.**
Always use `make` to build and run. If you are editing `CMakeLists.txt`, your changes must be mirrored in `.gitlab-ci.yml`.

**7. Code Style.**
Follow `.editorconfig`. Run `make lint` before committing. If cpplint complains — fix it.

---

## AI & Agents

Using AI (Copilot, ChatGPT, Claude, opencode, or any other tool) is **not forbidden**.

However:

- **You are responsible for the output.** Not the AI, not the model provider — you.
- Every line of AI-generated code must be **reviewed, understood, and verified** by you before it enters the repository.
- Run it. Test it. Read it. If you can't explain what it does — don't commit it.
- AI produces confident garbage more often than you think. Trust, but verify. Multiple times.
- If your PR turns out to be a pile of unchecked LLM slop — see Code of Conduct, p.1.

*AI is a tool, not a substitute for thinking.*

---

## Dogfooding

Before submitting a merge request, **use the application with your changes for at least a couple of days**.

Not just "it compiles and launches". Actually use it. Listen to an audiobook. Read an ebook. Test on mobile. Break things. Find the UX bugs you'll never see in a diff.

If you haven't eaten your own dog food — don't serve it to others.

---

## Getting Started

1. Fork the repository on [GitLab](https://gitlab.com/13werwolf13/absigami)
2. Clone your fork:
   ```bash
   git clone --recursive https://gitlab.com/<your-username>/absigami.git
   cd absigami
   ```
3. Install dependencies:
   - Qt6 (Core, Quick, QuickControls2, Widgets, Network, Multimedia, DBus, WebChannel, WebEngineQuick)
   - KF6 Kirigami
   - KF6 IdleTime
   - Qt6 Keychain
   - cpplint (for linting)
4. Build:
   ```bash
   make build
   ```
5. Run:
   ```bash
   make run
   ```

---

## Code Style

Follow [`.editorconfig`](.editorconfig). Run `make lint` before every commit. Fix what cpplint finds.

---

## Merge Requests

Before opening a merge request:

1. **`make lint`** — must pass clean
2. **`make build`** — must compile without errors
3. **Dogfood** — use your changes for a few days (see above)
4. **Commit messages** — clear, in English, describing what changed and why

When adding or changing dependencies:
- Update `CMakeLists.txt`
- Update `.gitlab-ci.yml` in the same commit

One commit = one logical change. Squash your garbage.

---

## License

By contributing, you agree that your contributions will be licensed under [GPL-3.0](LICENSE).
