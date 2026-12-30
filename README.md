# VoteReady Election Map

**tin+topo**

[![Python](https://img.shields.io/badge/Python-3.x-blue.svg)](https://www.python.org/)
[![Geopandas](https://img.shields.io/badge/Geopandas-Active-success.svg)](https://geopandas.org/)
[![AGOL](https://img.shields.io/badge/ArcGIS_Online-Ready-orange.svg)](https://www.arcgis.com/)

> A static, accessible voter-information guide that lets people explore polling locations, sample ballot content, ballot questions, and voting resources. The initial published-data scope is Hamilton County, Tennessee’s November 3, 2026 State and Federal General Election.

---

## Current Application

The GitHub Pages application is dependency-free and lives at the repository root:

```text
├── index.html                 # Accessible application shell
├── assets/css/styles.css      # Responsive interface styles
├── assets/js/election-data.js # Reviewed Hamilton County snapshot and official source links
└── assets/js/app.js           # Site selection and safe DOM rendering
```

The app does not collect, transmit, or persist user data. Site selection is kept only in the page URL fragment so a view can be shared without contacting a server.

### Publish with GitHub Pages

1. Push the repository to its intended public GitHub repository.
2. In **Settings → Pages**, choose **Deploy from a branch**.
3. Select the publishing branch (normally `main`) and the `/(root)` folder.
4. Before each new publication, review `assets/js/election-data.js` against the linked sources and update its retrieval date. Election data can change at any time.

GitHub Pages is appropriate for this public, static guide. It must not be used to store voter lookups, registration records, addresses, credentials, or service secrets. Any future personalized lookup needs a separately hosted backend with an approved privacy review.

## Data publishing requirements

- Obtain data from the responsible election authority and record its source and retrieval date. The current Hamilton County source pages are the [Notice of Election](https://elect.hamiltontn.gov/NovNoE.aspx), [early-voting locations](https://elect.hamiltontn.gov/ev.aspx), [Election Day polling places](https://elect.hamiltontn.gov/ed.aspx), and [official generic sample ballot](https://elect.hamiltontn.gov/Portals/12/HTML/GenSample.html).
- Have two people review polling locations, deadlines, and ballot text before publishing.
- Preserve source data outside this public repository when it contains restricted or personally identifying information.
- Do not infer a voter’s district from their address in the browser. Direct personalized lookups to the responsible election authority.

## Repository Structure

This project follows the standard `tin+topo` template structure to keep data, exploration, and production code completely separated:

```text
├── data/
│   ├── processed/         # Cleaned, derived, or finalized spatial data
│   └── raw/               # Original, unaltered spatial downloads (DO NOT COMMIT to Git)
├── notebooks/             # Jupyter Notebooks for spatial exploration and prototyping
├── scripts/               # Production-ready Python or Node.js scripts
├── src/                   # Reusable production Python code
├── .env.example           # Template for local environment variables and secrets
├── .gitignore             # Standard GIS ignore rules (blocks massive spatial binaries)
├── AGENTS.md and CLAUDE.md   # AI coding-agent constraints and project guidance
├── README.md              # Project documentation (You are here!)
└── requirements.txt       # Python dependencies (pandas, geopandas, arcgis, etc.)
```

## Development environments

The same setup script, `scripts/setup.sh`, prepares Codespaces, Cursor cloud agents, CI, and a local dev container. Node is pinned to 26.15.1 in `.nvmrc` and `.node-version`. GitHub Pages still publishes the repository root from the default branch; the local preview build writes `dist/` only for checks and the forwarded preview.

```bash
bash scripts/setup.sh
bash scripts/preview.sh
```

That serves the VoteReady preview at http://127.0.0.1:8080/. Rebuild with `npm run build` and recheck HTML plus internal links with `npm run check`.

### Phone: GitHub Codespaces

1. In the phone browser, open this repository on GitHub.
2. Choose **Code**, then **Codespaces**, then create a codespace on the branch you want.
3. Wait for the container to finish `scripts/setup.sh`. The site preview starts on port 8080.
4. Open the **Ports** tab and open port 8080 in the browser. The forwarded address looks like `https://<codespace>-8080.app.github.dev`.

Codespaces uses `.devcontainer/devcontainer.json`. Keep the codespace stopped when you are not using it.

### Cursor cloud agents

`.cursor/environment.json` runs `scripts/setup.sh` and starts the site preview on port 8080. Agents can rebuild with `bash scripts/with-node.sh node scripts/build-site.mjs` and recheck with `bash scripts/with-node.sh node scripts/check-site.mjs`.

### Windows PC: WSL2 and Reopen in Container

1. Install Docker Desktop with the WSL2 backend, plus VS Code or Cursor with the Dev Containers extension.
2. Clone this repository inside the WSL2 filesystem, not under `/mnt/c`.
3. Open that folder and run **Dev Containers: Reopen in Container**.
4. After the container starts, open the forwarded port 8080 preview.

The Windows host does not need a separate Node or Python install for this path.

### Secrets

Do not commit secrets or `.env`.

- Copy `.env.example` to a local `.env` only when a notebook or ArcGIS workflow needs those names.
- GitHub Codespaces, Cursor cloud agents, and CI do not need ArcGIS credentials to build or preview the static site.
- Production GitHub Pages hosting has no runtime secrets. Keep voter records, tokens, and passwords out of the repository.

## Getting Started

### 1. Clone the Repository
Clone this repository to your local machine (e.g., `C:\github\[project-name]`). Do not clone into a OneDrive-synced folder like `Documents` to avoid sync conflicts.

### 2. Configure Environment Variables
**Never commit actual credentials to GitHub.**
1. Create a copy of `.env.example` and rename it to `.env`.
2. Fill in only the values required by your project locally. Use ArcGIS named-user or OAuth authentication where available; do not put passwords, tokens, or certificates in source code.

### 3. Install Dependencies
Install the required libraries to run this project:

Python 3.11. `.venv` is the WSL environment. `venv` is the Windows environment. Create the one for the OS you are using, then install the development requirements (they include the production requirements):

```sh
# WSL / Linux
uv venv --python 3.11 --seed .venv
. .venv/bin/activate
python -m pip install -r requirements-dev.txt
```

```bat
REM Windows
uv venv --python 3.11 --seed venv
venv\Scripts\activate
python -m pip install -r requirements-dev.txt
```

### 4. Run Local Checks

```sh
pre-commit install
pre-commit run --all-files
ruff check .
```

Run `pytest` when the project includes tests.

---

## Data Handling Rules

1. **Large Spatial Files:** Do not commit `.shp`, `.gdb`, `.tif`, or any large spatial binaries to this repository.
2. **Raw Data:** Store all raw downloads in `data/raw/`. Treat this folder as read-only.
3. **Outputs:** Write all cleaned, intermediate, and final spatial outputs to `data/processed/`.

---

## AI Agent Compatibility

This repository is pre-configured to work with `tin+topo` AI coding assistants and enterprise models.
Please refer to [AGENTS.md](AGENTS.md) and [CLAUDE.md](CLAUDE.md) for specific instructions on how agents should interact with this codebase.

---

## Point of Contact

* **Project Owner:** Colin T. Stiles | cts@tinandtopo.com
* **Last Updated:** 2026-12-30
