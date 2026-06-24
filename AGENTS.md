# Rules for the agent

1. Do not make commits without my permission.
2. Commits must always include a brief clear description of changes in English.
3. Always run `make lint` and `make build -j$(nproc)` before committing; do not commit if they fail.
4. Build and run always via `make`.
5. Always respond in Russian.
6. Changes to dependencies in `CMakeLists.txt` must be mirrored in `.gitlab-ci.yml`.
7. Follow `.editorconfig` when editing code.
8. If changes are final and the task is resolved, check for unused code.
