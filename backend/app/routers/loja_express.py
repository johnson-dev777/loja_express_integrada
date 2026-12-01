"""Integração segura do Flutter Loja Express com Firebase Authentication e Firestore.

O FastAPI valida o Firebase ID token e reaplica as regras de autorização porque
o Firebase Admin SDK ignora as Firestore Security Rules.
"""

from __future__ import annotations

import logging
from decimal import Decimal, InvalidOperation, ROUND_HALF_UP
from typing import Any, Literal

from fastapi import APIRouter, Depends, HTTPException, status
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from pydantic import BaseModel, ConfigDict, Field, model_validator

from app.services.firebase_admin_service import (
    obter_app_firebase,
    obter_firestore_client,
    obter_server_timestamp,
)

logger = logging.getLogger(__name__)

bearer_scheme = HTTPBearer(auto_error=False)

router = APIRouter(
    prefix="/integracao/loja-express",
    tags=["Integração Loja Express"],
)

PERFIS_VALIDOS = {"admin", "cliente", "entregador"}

# Campos deliberadamente públicos. Novos campos no documento Firestore não
# serão expostos pelo endpoint /me sem uma decisão explícita.
CAMPOS_PUBLICOS_PERFIL = {
    "nome",
    "email",
    "telefone",
    "perfil",
    "ativo",
    "disponivel",
}

STATUS_ENTREGA = {
    "Atribuído": "Aceito",
    "Aceito": "Saiu para entrega",
    "Saiu para entrega": "Entregue",
}


class ItemPedidoEntrada(BaseModel):
    model_config = ConfigDict(extra="forbid")

    produto_id: int = Field(gt=0)
    quantidade: int = Field(ge=1, le=99)


class PedidoLojaEntrada(BaseModel):
    model_config = ConfigDict(extra="forbid")

    itens: list[ItemPedidoEntrada] = Field(min_length=1, max_length=50)
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)
    endereco: str = Field(min_length=3, max_length=500)
    complemento: str = Field(default="", max_length=200)
    referencia: str = Field(default="", max_length=300)

    @model_validator(mode="after")
    def validar_itens_unicos(self):
        ids = [item.produto_id for item in self.itens]

        if len(ids) != len(set(ids)):
            raise ValueError(
                "Envie cada produto apenas uma vez, com sua quantidade."
            )

        if not self.endereco.strip():
            raise ValueError("Informe um endereço de entrega válido.")

        return self


class AtribuirEntregadorEntrada(BaseModel):
    model_config = ConfigDict(extra="forbid")

    entregador_uid: str = Field(min_length=10, max_length=128)


class AtualizarStatusEntregaEntrada(BaseModel):
    model_config = ConfigDict(extra="forbid")

    status: Literal["Aceito", "Saiu para entrega", "Entregue"]


class CriarEntregadorEntrada(BaseModel):
    model_config = ConfigDict(extra="forbid")

    nome: str = Field(min_length=2, max_length=150)
    email: str = Field(min_length=5, max_length=254)
    senha: str = Field(min_length=8, max_length=128)
    telefone: str = Field(default="", max_length=30)


class AtualizarAtivoEntrada(BaseModel):
    model_config = ConfigDict(extra="forbid")

    ativo: bool


def obter_usuario_firebase(
    credenciais: HTTPAuthorizationCredentials | None = Depends(
        bearer_scheme
    ),
) -> dict[str, Any]:
    """Valida token Firebase, UID e perfil ativo salvo no Firestore."""

    if credenciais is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token Firebase ausente. Faça login novamente.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    token = credenciais.credentials.strip()

    if not token:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token Firebase inválido.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    try:
        app_firebase = obter_app_firebase()
        banco = obter_firestore_client()

    except Exception as exc:
        logger.error(
            "Falha ao inicializar Firebase Admin ou Firestore. Tipo: %s",
            type(exc).__name__,
        )

        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="A integração Firebase não está configurada no servidor.",
        ) from exc

    try:
        from firebase_admin import auth

        identidade = auth.verify_id_token(
            token,
            check_revoked=True,
            app=app_firebase,
        )

        uid = identidade.get("uid")

        if not uid:
            raise ValueError("Token sem UID.")

    except Exception as exc:
        # Inclui token inválido, expirado e revogado.
        logger.warning(
            "Falha na validação do Firebase ID Token. Tipo: %s",
            type(exc).__name__,
        )

        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Não foi possível validar sua sessão Firebase. Entre novamente.",
            headers={"WWW-Authenticate": "Bearer"},
        ) from exc

    try:
        snapshot = (
            banco.collection("usuarios")
            .document(uid)
            .get()
        )

    except Exception as exc:
        logger.error(
            "Falha ao consultar perfil Firestore. Tipo: %s",
            type(exc).__name__,
        )

        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Não foi possível consultar o perfil no Firestore.",
        ) from exc

    if not snapshot.exists:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="O perfil do usuário não foi encontrado.",
        )

    perfil = snapshot.to_dict() or {}
    papel = str(perfil.get("perfil", "")).strip().lower()

    if perfil.get("ativo") is not True or papel not in PERFIS_VALIDOS:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Usuário inativo ou com perfil inválido.",
        )

    return {
        "uid": uid,
        "perfil": perfil,
        "papel": papel,
        "banco": banco,
    }


def obter_cliente_firebase(
    usuario: dict[str, Any] = Depends(obter_usuario_firebase),
) -> dict[str, Any]:
    """Somente cliente ativo pode criar pedido."""

    if usuario["papel"] != "cliente":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Somente clientes com conta ativa podem criar pedidos.",
        )

    return usuario


def exigir_perfil(usuario: dict[str, Any], *perfis: str) -> None:
    if usuario["papel"] not in perfis:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Você não tem permissão para realizar esta operação.",
        )


def _buscar_documento_produto(banco: Any, produto_id: int):
    """Busca pelo ID do documento ou pelo campo id numérico."""

    referencia = banco.collection("produtos").document(str(produto_id))
    snapshot = referencia.get()

    if snapshot.exists:
        return snapshot

    encontrados = (
        banco.collection("produtos")
        .where("id", "==", produto_id)
        .limit(1)
        .get()
    )

    return encontrados[0] if encontrados else None


def preparar_itens_e_total(
    banco: Any,
    itens: list[ItemPedidoEntrada],
):
    """Obtém preços oficiais do Firestore e cria snapshot no pedido."""

    produtos_pedido: list[dict[str, Any]] = []
    total = Decimal("0.00")

    for item in itens:
        snapshot = _buscar_documento_produto(banco, item.produto_id)

        if snapshot is None or not snapshot.exists:
            raise ValueError(
                f"O produto {item.produto_id} não foi encontrado."
            )

        produto = snapshot.to_dict() or {}

        if produto.get("disponibilidade") is False:
            raise ValueError(
                f"O produto {produto.get('nome', item.produto_id)} está indisponível."
            )

        try:
            preco = Decimal(str(produto.get("preco")))
        except (InvalidOperation, TypeError, ValueError) as exc:
            raise ValueError(
                f"O preço do produto {item.produto_id} é inválido."
            ) from exc

        if not preco.is_finite() or preco <= 0:
            raise ValueError(
                f"O preço do produto {item.produto_id} é inválido."
            )

        preco = preco.quantize(
            Decimal("0.01"),
            rounding=ROUND_HALF_UP,
        )
        subtotal = (preco * item.quantidade).quantize(
            Decimal("0.01"),
            rounding=ROUND_HALF_UP,
        )
        total += subtotal

        try:
            id_produto = int(produto.get("id", item.produto_id))
        except (TypeError, ValueError):
            id_produto = item.produto_id

        produtos_pedido.append(
            {
                "id": id_produto,
                "nome": str(produto.get("nome", "Produto")),
                "descricao": str(produto.get("descricao", "")),
                "preco": float(preco),
                "imagem": str(produto.get("imagem", "")),
                "disponibilidade": (
                    produto.get("disponibilidade", True) is not False
                ),
                "quantidade": item.quantidade,
                "subtotal": float(subtotal),
            }
        )

    total = total.quantize(
        Decimal("0.01"),
        rounding=ROUND_HALF_UP,
    )

    if total <= 0:
        raise ValueError("O total calculado para o pedido é inválido.")

    return produtos_pedido, total


def _pedido_para_resposta(snapshot) -> dict[str, Any]:
    dados = snapshot.to_dict() or {}
    dados["pedido_id"] = snapshot.id
    return dados


@router.get(
    "/me",
    summary="Obter usuário Firebase autenticado",
)
def obter_me(
    usuario: dict[str, Any] = Depends(obter_usuario_firebase),
):
    perfil_publico = {
        chave: valor
        for chave, valor in usuario["perfil"].items()
        if chave in CAMPOS_PUBLICOS_PERFIL
    }

    return {
        "uid": usuario["uid"],
        "perfil": usuario["papel"],
        "usuario": perfil_publico,
    }


@router.post(
    "/pedidos",
    status_code=status.HTTP_201_CREATED,
)
def criar_pedido_loja_express(
    entrada: PedidoLojaEntrada,
    cliente: dict[str, Any] = Depends(obter_cliente_firebase),
):
    """Cria pedido usando preços oficiais do Firestore."""

    banco = cliente["banco"]

    try:
        produtos_pedido, total = preparar_itens_e_total(
            banco,
            entrada.itens,
        )
    except ValueError as exc:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(exc),
        ) from exc

    dados_pedido = {
        "clienteUid": cliente["uid"],
        "produtos": produtos_pedido,
        "total": float(total),
        "latitude": entrada.latitude,
        "longitude": entrada.longitude,
        "endereco": entrada.endereco.strip(),
        "complemento": entrada.complemento.strip(),
        "referencia": entrada.referencia.strip(),
        "dataPedido": obter_server_timestamp(),
        "dataAtualizacao": obter_server_timestamp(),
        "status": "Recebido",
    }

    try:
        referencia = banco.collection("pedidos").document()
        referencia.set(dados_pedido)
    except Exception as exc:
        logger.error(
            "Falha ao salvar pedido no Firestore. Tipo: %s",
            type(exc).__name__,
        )
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Não foi possível salvar o pedido no Firestore. Tente novamente.",
        ) from exc

    return {
        "mensagem": "Pedido criado com sucesso.",
        "pedido_id": referencia.id,
        "total": float(total),
        "status": "Recebido",
    }


@router.get(
    "/pedidos",
    summary="Listar pedidos conforme o perfil autenticado",
)
def listar_pedidos_firebase(
    usuario: dict[str, Any] = Depends(obter_usuario_firebase),
):
    consulta = usuario["banco"].collection("pedidos")

    if usuario["papel"] == "cliente":
        consulta = consulta.where(
            "clienteUid",
            "==",
            usuario["uid"],
        )
    elif usuario["papel"] == "entregador":
        consulta = consulta.where(
            "entregadorUid",
            "==",
            usuario["uid"],
        )

    try:
        return [
            _pedido_para_resposta(snapshot)
            for snapshot in consulta.stream()
        ]
    except Exception as exc:
        logger.error(
            "Falha ao consultar pedidos no Firestore. Tipo: %s",
            type(exc).__name__,
        )
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Não foi possível consultar os pedidos no Firestore.",
        ) from exc


@router.get(
    "/pedidos/{pedido_id}",
    summary="Consultar um pedido específico",
)
def obter_pedido_firebase(
    pedido_id: str,
    usuario: dict[str, Any] = Depends(obter_usuario_firebase),
):
    banco = usuario["banco"]

    try:
        snapshot = (
            banco.collection("pedidos")
            .document(pedido_id)
            .get()
        )
    except Exception as exc:
        logger.error(
            "Falha ao consultar pedido no Firestore. Tipo: %s",
            type(exc).__name__,
        )
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Não foi possível consultar o pedido no Firestore.",
        ) from exc

    if not snapshot.exists:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Pedido não encontrado.",
        )

    pedido = snapshot.to_dict() or {}
    papel = usuario["papel"]
    uid = usuario["uid"]

    autorizado = (
        papel == "admin"
        or (papel == "cliente" and pedido.get("clienteUid") == uid)
        or (
            papel == "entregador"
            and pedido.get("entregadorUid") == uid
        )
    )

    if not autorizado:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Acesso negado a este pedido.",
        )

    pedido["pedido_id"] = snapshot.id
    return pedido


@router.post(
    "/entregadores",
    status_code=status.HTTP_201_CREATED,
    summary="Criar conta de entregador (admin)",
)
def criar_entregador(
    entrada: CriarEntregadorEntrada,
    usuario: dict[str, Any] = Depends(obter_usuario_firebase),
):
    exigir_perfil(usuario, "admin")

    from firebase_admin import auth

    email = entrada.email.strip().lower()

    try:
        conta = auth.create_user(
            email=email,
            password=entrada.senha,
            display_name=entrada.nome.strip(),
            app=obter_app_firebase(),
        )
    except Exception as exc:
        logger.error(
            "Falha ao criar conta de entregador. Tipo: %s",
            type(exc).__name__,
        )
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Não foi possível criar a conta. Verifique se o e-mail já está cadastrado.",
        ) from exc

    dados_perfil = {
        "nome": entrada.nome.strip(),
        "email": email,
        "telefone": entrada.telefone.strip(),
        "perfil": "entregador",
        "ativo": True,
        "disponivel": True,
    }

    try:
        usuario["banco"].collection("usuarios").document(
            conta.uid
        ).set(dados_perfil)
    except Exception as exc:
        try:
            auth.delete_user(
                conta.uid,
                app=obter_app_firebase(),
            )
        except Exception as erro_remocao:
            logger.error(
                "Falha ao remover conta após erro no perfil. Tipo: %s",
                type(erro_remocao).__name__,
            )

        logger.error(
            "Falha ao salvar perfil do entregador. Tipo: %s",
            type(exc).__name__,
        )
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Não foi possível gravar o perfil do entregador no Firestore.",
        ) from exc

    return {
        "uid": conta.uid,
        **dados_perfil,
    }


@router.patch(
    "/entregadores/{entregador_uid}/ativo",
    summary="Ativar ou desativar conta de entregador (admin)",
)
def atualizar_ativo_entregador(
    entregador_uid: str,
    entrada: AtualizarAtivoEntrada,
    usuario: dict[str, Any] = Depends(obter_usuario_firebase),
):
    exigir_perfil(usuario, "admin")

    banco = usuario["banco"]
    referencia = banco.collection("usuarios").document(entregador_uid)

    try:
        from firebase_admin import firestore

        transacao = banco.transaction()

        @firestore.transactional
        def executar(transacao):
            # A leitura e a escrita do estado do entregador ficam na mesma
            # transação usada pela atribuição de pedidos.
            snapshot = referencia.get(transaction=transacao)

            if not snapshot.exists:
                raise HTTPException(
                    status_code=status.HTTP_404_NOT_FOUND,
                    detail="Entregador não encontrado.",
                )

            perfil = snapshot.to_dict() or {}

            if perfil.get("perfil") != "entregador":
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="O usuário informado não é entregador.",
                )

            if entrada.ativo is False and perfil.get("disponivel") is False:
                raise HTTPException(
                    status_code=status.HTTP_409_CONFLICT,
                    detail=(
                        "O entregador está com uma entrega em andamento "
                        "e não pode ser desativado."
                    ),
                )

            transacao.update(
                referencia,
                {"ativo": entrada.ativo},
            )

            return {
                "uid": entregador_uid,
                "ativo": entrada.ativo,
            }

        return executar(transacao)

    except HTTPException:
        raise
    except Exception as exc:
        logger.error(
            "Falha ao atualizar entregador. Tipo: %s",
            type(exc).__name__,
        )
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Não foi possível atualizar o entregador.",
        ) from exc


@router.get(
    "/entregadores/disponiveis",
    summary="Listar entregadores disponíveis (admin)",
)
def listar_entregadores_disponiveis(
    usuario: dict[str, Any] = Depends(obter_usuario_firebase),
):
    exigir_perfil(usuario, "admin")

    try:
        documentos = (
            usuario["banco"]
            .collection("usuarios")
            .where("perfil", "==", "entregador")
            .where("ativo", "==", True)
            .where("disponivel", "==", True)
            .stream()
        )

        resultado = []
        for doc in documentos:
            dados = doc.to_dict() or {}
            resultado.append(
                {
                    "uid": doc.id,
                    "nome": dados.get("nome", ""),
                    "email": dados.get("email", ""),
                    "telefone": dados.get("telefone", ""),
                    "disponivel": True,
                }
            )

        return resultado

    except Exception as exc:
        logger.error(
            "Falha ao consultar entregadores disponíveis. Tipo: %s",
            type(exc).__name__,
        )
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Não foi possível consultar os entregadores.",
        ) from exc


@router.patch(
    "/pedidos/{pedido_id}/atribuir",
    summary="Atribuir entregador a um pedido (admin)",
)
def atribuir_entregador(
    pedido_id: str,
    entrada: AtribuirEntregadorEntrada,
    usuario: dict[str, Any] = Depends(obter_usuario_firebase),
):
    exigir_perfil(usuario, "admin")

    banco = usuario["banco"]
    pedido_ref = banco.collection("pedidos").document(pedido_id)
    entregador_uid = entrada.entregador_uid.strip()
    entregador_ref = banco.collection("usuarios").document(entregador_uid)

    try:
        from firebase_admin import firestore

        transacao = banco.transaction()

        @firestore.transactional
        def executar(transacao):
            pedido_snap = pedido_ref.get(transaction=transacao)
            entregador_snap = entregador_ref.get(transaction=transacao)

            if not pedido_snap.exists:
                raise HTTPException(
                    status_code=status.HTTP_404_NOT_FOUND,
                    detail="Pedido não encontrado.",
                )

            if not entregador_snap.exists:
                raise HTTPException(
                    status_code=status.HTTP_404_NOT_FOUND,
                    detail="Entregador não encontrado.",
                )

            pedido = pedido_snap.to_dict() or {}
            entregador = entregador_snap.to_dict() or {}

            if pedido.get("status") == "Entregue":
                raise HTTPException(
                    status_code=status.HTTP_409_CONFLICT,
                    detail=(
                        "Este pedido já foi entregue. "
                        "Não é permitido trocar o entregador."
                    ),
                )

            if pedido.get("entregadorUid"):
                raise HTTPException(
                    status_code=status.HTTP_409_CONFLICT,
                    detail=(
                        "Este pedido já possui um entregador atribuído. "
                        "Não é permitido substituí-lo."
                    ),
                )

            if pedido.get("status") != "Recebido":
                raise HTTPException(
                    status_code=status.HTTP_409_CONFLICT,
                    detail=(
                        "Somente pedidos com status Recebido e sem entregador "
                        "podem receber uma atribuição."
                    ),
                )

            if (
                entregador.get("perfil") != "entregador"
                or entregador.get("ativo") is not True
                or entregador.get("disponivel") is not True
            ):
                raise HTTPException(
                    status_code=status.HTTP_409_CONFLICT,
                    detail="O entregador não está ativo e disponível.",
                )

            nome = str(
                entregador.get("nome")
                or entregador.get("email")
                or "Entregador"
            )
            agora = obter_server_timestamp()

            transacao.update(
                pedido_ref,
                {
                    "entregadorUid": entregador_uid,
                    "entregadorNome": nome,
                    "dataAtribuicao": agora,
                    "dataAtualizacao": agora,
                    "status": "Atribuído",
                },
            )
            transacao.update(
                entregador_ref,
                {"disponivel": False},
            )

            return {
                "pedido_id": pedido_id,
                "entregadorUid": entregador_uid,
                "entregadorNome": nome,
                "status": "Atribuído",
            }

        return executar(transacao)

    except HTTPException:
        raise
    except Exception as exc:
        logger.error(
            "Falha ao atribuir entregador. Tipo: %s",
            type(exc).__name__,
        )
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Não foi possível atribuir o entregador. Tente novamente.",
        ) from exc


@router.patch(
    "/pedidos/{pedido_id}/status",
    summary="Atualizar andamento da entrega (entregador)",
)
def atualizar_status_entrega(
    pedido_id: str,
    entrada: AtualizarStatusEntregaEntrada,
    usuario: dict[str, Any] = Depends(obter_usuario_firebase),
):
    exigir_perfil(usuario, "entregador")

    banco = usuario["banco"]
    pedido_ref = banco.collection("pedidos").document(pedido_id)
    entregador_ref = banco.collection("usuarios").document(usuario["uid"])

    try:
        from firebase_admin import firestore

        transacao = banco.transaction()

        @firestore.transactional
        def executar(transacao):
            pedido_snap = pedido_ref.get(transaction=transacao)
            entregador_snap = entregador_ref.get(transaction=transacao)

            if not pedido_snap.exists:
                raise HTTPException(
                    status_code=status.HTTP_404_NOT_FOUND,
                    detail="Pedido não encontrado.",
                )

            if not entregador_snap.exists:
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Perfil do entregador não encontrado.",
                )

            pedido = pedido_snap.to_dict() or {}
            entregador = entregador_snap.to_dict() or {}

            if pedido.get("entregadorUid") != usuario["uid"]:
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Este pedido não está atribuído a você.",
                )

            if entregador.get("ativo") is not True:
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Entregador inativo.",
                )

            status_atual = pedido.get("status")
            proximo_status = STATUS_ENTREGA.get(status_atual)

            if entrada.status != proximo_status:
                raise HTTPException(
                    status_code=status.HTTP_409_CONFLICT,
                    detail=f"Transição inválida. Status atual: {status_atual}.",
                )

            agora = obter_server_timestamp()
            transacao.update(
                pedido_ref,
                {
                    "status": entrada.status,
                    "dataAtualizacao": agora,
                },
            )

            if entrada.status == "Entregue":
                transacao.update(
                    entregador_ref,
                    {
                        "disponivel": True,
                        "ultimoPedidoEntregueId": pedido_id,
                    },
                )

            return {
                "pedido_id": pedido_id,
                "status": entrada.status,
            }

        return executar(transacao)

    except HTTPException:
        raise
    except Exception as exc:
        logger.error(
            "Falha ao atualizar status da entrega. Tipo: %s",
            type(exc).__name__,
        )
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Não foi possível atualizar o status da entrega.",
        ) from exc
