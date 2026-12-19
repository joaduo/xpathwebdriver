# Plan: Modernización de `xpathwebdriver` — release 2.1.1

Fecha: 2026-12-19
Estado: implementado (5 commits en master; publicación a PyPI pendiente —
la hará el usuario manualmente). Verificado localmente: suite completa verde
en macOS con Chrome real, wheel/sdist OK, smoke test del entry point.

Notas de implementación (desvíos menores del plan original):
- `uv_build` no soporta flat layout por defecto → se usó
  `[tool.uv.build-backend] module-root = "."` (sin reestructurar a src/).
- `license-files = ["LICENSE"]` (PEP 639) necesario para que el sdist/wheel
  incluyan el LICENSE.
- Fixes extra encontrados durante la implementación: `test.sh` enmascaraba
  el exit code de python (el CI nunca podía fallar por tests rotos) y
  `webdriver_browser_kwargs` default `{}` se mutaba entre instancias.
- Flake de tests diagnosticado: race de chromedriver con navegaciones
  client-side (form submit) → `get_url()` ahora verifica y reintenta.

Renovación del packaging (`setup.py`/`requirements*.txt` → `pyproject.toml` +
`uv`), fix de un bug de headless, modernización del workflow de GitHub Actions,
verificación de que los tests pasen y preparación del release `2.1.1` a PyPI.
Referencias: `async_cast` (backend `uv_build`, CI con `uv`) y `rel_imp`
(setuptools backend, CI con matrix + ruff).

## Estado actual (hallazgos)

- `setup.py` (setuptools) con `version='2.1.0'`, `find_packages()` y un `script`
  `xpathwebdriver/commands/xpathshell` (archivo sin `.py` dentro del paquete).
- **Bug de packaging**: `setup.py` hace `open('README')` (sin extensión) — ese
  archivo solo existe si antes se corrió `pandoc` vía `sdist.sh`. Con
  `readme = "README.md"` en pyproject esto se resuelve (PyPI acepta markdown).
- **Bug de packaging**: `find_packages()` incluye `xpathwebdriver_tests`
  (tiene `__init__.py`) → los tests se están publicando dentro del wheel/sdist.
- Deps reales del paquete (imports top-level):
  - `selenium` — `xpath_browser.py`, `webdriver_manager.py`, etc.
  - `parsel` — `xpath_browser.py`
  - `pyvirtualdisplay` — `webdriver_manager.py`
  - `Pillow` — solo `xpathwebdriver/ImagesComparator.py` (módulo público pero
    opcional: el README dice "not automatically installed to keep basic
    requirements low").
  - `ipython` — solo `simple_shell.embed()` con fallback a `ipdb`→`pdb`
    (opcional también).
- `requirements.txt` mezcla runtime y dev; `requirements.tests.txt` solo tiene
  `bottle` (servidor HTTP embebido de los tests).
- **Bug funcional**: `webdriver_headless` no funciona salvo que también haya
  `webdriver_browser_profile` — `_new_webdriver()` solo construye
  `Options` (donde se aplica `--headless`) cuando `profile_dir` está seteado
  (`webdriver_manager.py` ~línea 174). Además el `if` exterior solo cubre
  Firefox/Chrome (Edge/Safari nunca reciben options por esta vía).
- Tests: `unittest`, 8 archivos en `xpathwebdriver_tests/`. Cada archivo es un
  proceso separado (`run_tests.sh` → `test.sh`, que usa `.venv/bin/python3` si
  existe). Levantan Chrome real vía selenium + servidor `bottle` local en
  `localhost:8080` — **no requieren red externa**. `test_ImagesComparator.py`
  necesita los binarios `compare` (imagemagick) y `findimagedupes`, y por eso
  `run_tests.sh` solo lo corre en Linux (salta en Darwin).
- `run_gh_ci.sh`: apt-get de `imagemagick findimagedupes xvfb chromium-browser`
  + pip install de requirements + `XPATHWD_VIRTUAL_DISPLAY_*`. Frágil
  (`chromium-browser` en ubuntu-22.04 es snap).
- CI actual: `.github/workflows/xpwd_ci.yml` = checkout@v4 + `./run_gh_ci.sh`,
  `on: [workflow_dispatch, push]` (cualquier rama). El badge del README apunta
  a este archivo — **conservar el nombre** para no romperlo.
- Sin tags de git; releases manuales. Nombre en PyPI: `xpathwebdriver`
  (mantener exactamente — cambiarlo crearía un paquete nuevo).
- Rama default: `master`. Último commit: 2026-07-02.
- `.gitignore` cubre `venv` pero **no `.venv`** (lo crea `uv sync`).
- Código sin sintaxis 3.10+ (sin `match`, sin `X | Y` en annotations) →
  `requires-python = ">=3.9"` es viable.

## Decisiones tomadas

- **Backend**: `uv_build` (precedente `async_cast`). El paquete
  `xpathwebdriver/` está en raíz (flat layout), soportado por uv_build.
  Fallback si falla: `setuptools>=77` (precedente `rel_imp`) con
  `[tool.setuptools.packages.find]` excluyendo `xpathwebdriver_tests*`.
- **Python mínimo**: `>=3.9`, classifiers 3.9–3.13. CI matrix completa.
- **Deps**: `selenium>=4.6` (selenium-manager auto-resuelve chromedriver →
  simplifica local y CI; el código ya usa APIs de Selenium 4 como `options=`),
  `parsel>=1.6`, `pyvirtualdisplay>=0.2.1`.
- **Extras opcionales** (respetando la filosofía del README):
  `images = ["Pillow>=9"]`, `shell = ["ipython>=8"]`.
- **Dev group** (PEP 735, como async_cast): `bottle>=0.12.19` + `Pillow>=9`
  (los tests de ImagesComparator lo necesitan).
- **Entry point**: reemplazar `scripts=` por
  `[project.scripts] xpathshell = "xpathwebdriver.simple_shell:main"`
  (`main(argv=None)` ya existe y es invocable sin args).
- **Fix headless**: en `_new_webdriver()`, construir `options` cuando
  `webdriver_headless` **o** `profile_dir` estén seteados, para cualquier
  browser soportado por `_create_browser_options` (sin pisar `options` ya
  presente en `webdriver_browser_kwargs`). Necesario para CI sin xvfb y es un
  bug real que afecta usuarios.
- **CI sin xvfb**: `XPATHWD_WEBDRIVER_HEADLESS=True` (el parser de bools usa
  `eval`, hay que pasar `True`). Los runners `ubuntu-latest` ya traen
  Chrome + ChromeDriver; selenium-manager cubre cualquier mismatch.
- **Eliminados**: `setup.py`, `requirements.txt`, `requirements.tests.txt`,
  `sdist.sh` (pandoc→RST ya no hace falta), `run_gh_ci.sh` (absorbido por el
  workflow). Nuevo `build.sh` con uv (estilo async_cast).
- **Versión**: `2.1.1` directo en `pyproject.toml`. Sin tags previos; el
  usuario publica a PyPI manualmente.

## Fase 1 — pyproject.toml + packaging

- [ ] Crear `pyproject.toml`:

```toml
[build-system]
requires = ["uv_build>=0.9,<0.14"]
build-backend = "uv_build"

[project]
name = "xpathwebdriver"
version = "2.1.1"
description = "Selenium/webdriver wrapper for XPath and CSS selection"
readme = "README.md"
requires-python = ">=3.9"
license = "MIT"
authors = [{name = "Joaquin Duo", email = "joaduo@gmail.com"}]
keywords = ["testing", "automation", "web", "unittest", "webdriver",
            "selenium", "xpath", "css"]
classifiers = [
    "Development Status :: 4 - Beta",
    "Intended Audience :: Developers",
    "Operating System :: OS Independent",
    "Programming Language :: Python :: 3",
    "Programming Language :: Python :: 3.9",
    "Programming Language :: Python :: 3.10",
    "Programming Language :: Python :: 3.11",
    "Programming Language :: Python :: 3.12",
    "Programming Language :: Python :: 3.13",
    "Topic :: Software Development :: Testing",
]

[project.urls]
Homepage = "https://github.com/joaduo/xpathwebdriver"
Issues = "https://github.com/joaduo/xpathwebdriver/issues"

[project.scripts]
xpathshell = "xpathwebdriver.simple_shell:main"

[project.optional-dependencies]
images = ["Pillow>=9"]
shell = ["ipython>=8"]

[project.dependencies]
selenium = ">=4.6"
parsel = ">=1.6"
pyvirtualdisplay = ">=0.2.1"

[dependency-groups]
dev = [
    "bottle>=0.12.19",
    "Pillow>=9",
]
```

  - Si uv_build no infiere el módulo por el layout plano, agregar
    `[tool.uv.build-backend] module-name = "xpathwebdriver"`.
  - Verificar versión de `uv_build` compatible con el uv instalado.

- [ ] `uv lock` y commitear `uv.lock`.
- [ ] Agregar `.venv/` al `.gitignore`.
- [ ] `uv build` → inspeccionar el wheel: debe contener `xpathwebdriver/`
      y **no** `xpathwebdriver_tests/`; entry point `xpathshell`; sdist con
      `README.md` y `LICENSE`.
- [ ] Smoke test: `uv venv /tmp/xpwd-venv && uv pip install --python
      /tmp/xpwd-venv/bin/python dist/*.whl && .../python -c "import
      xpathwebdriver"` y `xpathshell --help` (o `--settings-help`).

## Fase 2 — Fix headless + tests

- [ ] Arreglar `_new_webdriver()` en `webdriver_manager.py`: construir
      `options` cuando `webdriver_headless` o `profile_dir`, para todos los
      browsers que `_create_browser_options` soporta; respetar
      `'options' not in kwargs`. Cuidar el caso `Remote` (no forzar options
      genéricas si no aplica).
- [ ] Agregar test unitario en `test_WebdrivrManager_browser_options.py`
      (con mocks, sin browser real): `webdriver_headless=True` →
      `webdriver.Chrome` recibe `options` con `--headless` aunque no haya
      profile. Archivo ya importa `patch`/`Mock`.
- [ ] `uv sync` → crea `.venv` (test.sh lo detecta automáticamente).
- [ ] Correr `./run_tests.sh` en macOS. Chrome está instalado; selenium>=4.6
      baja chromedriver vía selenium-manager. Anotar cualquier test roto por
      Selenium 4 y arreglarlo.
- [ ] `test_ImagesComparator` se salta en Darwin (sin `compare`/
      `findimagedupes` local). Opcional: `brew install imagemagick
      findimagedupes` para correrlo también en local.
- [ ] `./run_tests_full.sh` (incluye examples) — opcional pero recomendado.

## Fase 3 — CI GitHub Actions

- [ ] Reescribir `.github/workflows/xpwd_ci.yml` (mantener nombre → badge del
      README sigue funcionando):

```yaml
name: tests
on:
  push:
    branches: [master]
  pull_request:
  workflow_dispatch:

jobs:
  tests:
    runs-on: ubuntu-latest
    strategy:
      fail-fast: false
      matrix:
        python: ["3.9", "3.10", "3.11", "3.12", "3.13"]
    steps:
      - uses: actions/checkout@v4
      - uses: astral-sh/setup-uv@v10   # o SHA pineado como async_cast
      - run: uv python install ${{ matrix.python }}
      - run: uv sync --locked --python ${{ matrix.python }}
      - name: Install image comparison tools
        run: sudo apt-get update && sudo apt-get install -y imagemagick findimagedupes
      - name: Run tests
        env:
          XPATHWD_WEBDRIVER_HEADLESS: "True"
        run: ./run_tests.sh
```

  - `uv sync` crea `.venv/` → `test.sh` lo usa sin cambios.
  - Sin xvfb ni instalación de Chrome (preinstalado en runners +
    selenium-manager). Si headless resulta flaky en CI, fallback:
    `sudo apt-get install -y xvfb` + `xvfb-run -a ./run_tests.sh`.
- [ ] Borrar `run_gh_ci.sh`.
- [ ] Push a `master` (o PR) y verificar workflow verde + badge.

## Fase 4 — Docs, build y release

- [ ] README:
  - [ ] Instalación: `pip install xpathwebdriver` + mención de extras
        (`pip install 'xpathwebdriver[images,shell]'`).
  - [ ] La sección "download chromedriver manually" queda obsoleta con
        selenium-manager — aclarar que selenium>=4.6 lo resuelve solo.
  - [ ] Agregar badge de versión PyPI (`pypi/v/xpathwebdriver`) — opcional.
- [ ] Crear `CHANGELOG.md` con entrada `2.1.1` (packaging moderno, fix
      headless, selenium>=4.6, CI renovado).
- [ ] Reescribir `build.sh` (estilo async_cast): `uv build` + `uvx twine
      check dist/*` + hint `uv publish`.
- [ ] Borrar `sdist.sh` (pandoc/RST ya no aplica).
- [ ] `uv build` final + smoke test del wheel/sdist en venv limpio.
- [ ] Commits ordenados por fase; tag `v2.1.1` opcional (no hay convención
      previa). Publicación a PyPI manual por el usuario.

## Riesgos / notas

- `uv_build` con flat layout + `xpathwebdriver_tests/` hermano: debería
  inferir `xpathwebdriver` por nombre de proyecto, pero si se queja →
  fallback setuptools (Fase 1 ya lo contempla).
- `selenium>=4.6` sube el piso (antes `>=3.0.2`): el código ya usa APIs de
  Selenium 4 en varios paths (`options=`, `switch_to_alert`), así que en la
  práctica ya requería 4.x. Documentar en CHANGELOG.
- `pyvirtualdisplay` es puro Python pero está semi-abandonado (última 3.0,
  2023): `uv lock` confirmará compatibilidad con 3.12/3.13; en Windows nunca
  aplicó (POSIX-only de facto) — sin cambio respecto a hoy.
- Fix de headless cambia comportamiento (options ahora se crean también sin
  profile): bajo riesgo, `_create_browser_options` ya está testeada.
- Matrix de 5 Pythons × ~8 tests con Chrome real: CI más pesado que antes;
  headless lo compensa. Si es excesivo, recortar a `["3.10","3.12","3.13"]`.
- `bottle.run` + `ThreadingMixIn` en tests: warnings en Python nuevo,
  no bloquea.

## Verificación final

- [ ] `uv lock && uv sync` limpio; `.venv/` creado y usado por `test.sh`.
- [ ] `./run_tests.sh` verde en local (macOS, Chrome real).
- [ ] `uv build` produce sdist + wheel correctos (sin tests adentro,
      `xpathshell` entry point, extras `images`/`shell`).
- [ ] CI verde en GitHub Actions con matrix 3.9–3.13; badge del README OK.
- [ ] `xpathwebdriver 2.1.1` publicado en PyPI por el usuario.
