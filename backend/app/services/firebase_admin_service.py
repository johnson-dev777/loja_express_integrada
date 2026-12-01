"""Inicialização segura do Firebase Admin SDK para a integração Loja Express."""

from __future__ import annotations

import json
import os
from functools import lru_cache
from pathlib import Path
from typing import Any

from dotenv import load_dotenv

load_dotenv()


@lru_cache(maxsize=1)
def obter_app_firebase():
    """Inicializa (ou reutiliza) a aplicação padrão do Firebase Admin."""

    import firebase_admin
    from firebase_admin import credentials

    try:
        return firebase_admin.get_app()
    except ValueError:
        pass

    project_id = os.getenv("FIREBASE_PROJECT_ID", "loja-express-f673b")
    json_credencial = os.getenv("FIREBASE_SERVICE_ACCOUNT_JSON")
    caminho_credencial = os.getenv("GOOGLE_APPLICATION_CREDENTIALS")

    if json_credencial:
        try:
            dados = json.loads(json_credencial)
        except json.JSONDecodeError as exc:
            raise RuntimeError(
                "FIREBASE_SERVICE_ACCOUNT_JSON não contém um JSON válido."
            ) from exc
        credencial = credentials.Certificate(dados)
    elif caminho_credencial:
        caminho = Path(caminho_credencial).expanduser()
        if not caminho.is_file():
            raise RuntimeError(
                "O arquivo indicado em GOOGLE_APPLICATION_CREDENTIALS não existe. "
                "Confira o caminho no .env."
            )
        credencial = credentials.Certificate(str(caminho))
    else:
        credencial = credentials.ApplicationDefault()

    return firebase_admin.initialize_app(
        credencial,
        options={"projectId": project_id},
    )


def obter_firestore_client():
    """Retorna o cliente Firestore vinculado ao Firebase Admin."""

    from firebase_admin import firestore
    return firestore.client(app=obter_app_firebase())


def obter_server_timestamp() -> Any:
    """Retorna o sentinel de timestamp gerado pelo servidor Firestore."""

    from firebase_admin import firestore
    return firestore.SERVER_TIMESTAMP
