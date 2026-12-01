
import pytest
from fastapi.testclient import TestClient

import firebase_admin.auth as firebase_auth
import firebase_admin.firestore as firebase_firestore
import app.routers.loja_express as loja_express

from app.main import app


# ============================================================
# FIRESTORE FALSO PARA TESTES DE AUTORIZAÇÃO
# ============================================================

class DocumentoFake:
    def __init__(self, uid, dados=None, existe=True):
        self.id = uid
        self.dados = dict(dados or {})
        self.exists = existe

    def to_dict(self):
        return dict(self.dados)


class TransacaoFake:
    def update(self, referencia, dados):
        referencia.update(dados)


class ReferenciaFake:
    def __init__(self, uid, banco, colecao):
        self.uid = uid
        self.banco = banco
        self.colecao = colecao

    def _armazenamento(self):
        return self.banco.dados_por_colecao.setdefault(
            self.colecao,
            {},
        )

    def get(self, transaction=None):
        dados = self._armazenamento().get(self.uid)

        if dados is None:
            return DocumentoFake(self.uid, existe=False)

        return DocumentoFake(self.uid, dados=dados)

    def set(self, dados):
        self._armazenamento()[self.uid] = dict(dados)

    def update(self, dados):
        atual = self._armazenamento().get(self.uid)

        if atual is None:
            raise KeyError(f"Documento {self.uid} inexistente.")

        atual.update(dados)


class ConsultaFake:
    def __init__(self, banco, colecao):
        self.banco = banco
        self.colecao = colecao
        self.filtros = []

    def where(self, campo, operador, valor):
        self.filtros.append((campo, operador, valor))
        return self

    def limit(self, quantidade):
        self.quantidade = quantidade
        return self

    def _resultados(self):
        documentos = self.banco.dados_por_colecao.setdefault(
            self.colecao,
            {},
        )
        resultado = []

        for uid, dados in documentos.items():
            corresponde = all(
                operador == "==" and dados.get(campo) == valor
                for campo, operador, valor in self.filtros
            )

            if corresponde:
                resultado.append(DocumentoFake(uid, dados))

        return resultado

    def stream(self):
        return self._resultados()

    def get(self):
        resultados = self._resultados()
        limite = getattr(self, "quantidade", None)

        return resultados[:limite] if limite else resultados


class ColecaoFake:
    def __init__(self, banco, nome):
        self.banco = banco
        self.nome = nome

    def document(self, uid=None):
        if uid is None:
            uid = (
                f"gerado-"
                f"{len(self.banco.dados_por_colecao.get(self.nome, {})) + 1}"
            )

        return ReferenciaFake(uid, self.banco, self.nome)

    def where(self, campo, operador, valor):
        consulta = ConsultaFake(self.banco, self.nome)

        # Registra o primeiro filtro da consulta.
        consulta.where(campo, operador, valor)

        return consulta


class BancoFake:
    def __init__(self):
        self.dados_por_colecao = {
            "usuarios": {},
            "pedidos": {},
            "produtos": {},
        }

    @property
    def usuarios(self):
        return self.dados_por_colecao["usuarios"]

    @property
    def pedidos(self):
        return self.dados_por_colecao["pedidos"]

    def collection(self, nome):
        return ColecaoFake(self, nome)

    def transaction(self):
        return TransacaoFake()


# ============================================================
# FIXTURE: AMBIENTE FIREBASE SIMULADO
# ============================================================

@pytest.fixture
def ambiente_firebase(monkeypatch):
    """
    Substitui Firebase Authentication e Firestore por mocks.
    Nenhuma operação é realizada no Firebase real.
    """

    banco = BancoFake()

    identidades = {
        "token-admin": {"uid": "uid-admin"},
        "token-cliente": {"uid": "uid-cliente"},
        "token-cliente-2": {"uid": "uid-cliente-2"},
        "token-entregador": {"uid": "uid-entregador"},
        "token-entregador-2": {"uid": "uid-entregador-2"},
        "token-inativo": {"uid": "uid-inativo"},
        "token-sem-perfil": {"uid": "uid-sem-perfil"},
    }

    banco.usuarios.update({
        "uid-admin": {
            "nome": "Administrador de Teste",
            "perfil": "admin",
            "ativo": True,
        },
        "uid-cliente": {
            "nome": "Cliente de Teste",
            "perfil": "cliente",
            "ativo": True,
        },
        "uid-cliente-2": {
            "nome": "Segundo Cliente",
            "perfil": "cliente",
            "ativo": True,
        },
        "uid-entregador": {
            "nome": "Entregador de Teste",
            "perfil": "entregador",
            "ativo": True,
            "disponivel": True,
        },
        "uid-entregador-2": {
            "nome": "Segundo Entregador",
            "perfil": "entregador",
            "ativo": True,
            "disponivel": True,
        },
        "uid-inativo": {
            "nome": "Usuário Inativo",
            "perfil": "cliente",
            "ativo": False,
        },
    })

    chamadas_validacao = []

    def verificar_token(token, **kwargs):
        chamadas_validacao.append((token, kwargs))

        if token in {
            "token-invalido",
            "token-expirado",
            "token-revogado",
        }:
            raise ValueError("Token inválido, expirado ou revogado")

        if token not in identidades:
            raise ValueError("Token desconhecido")

        return identidades[token]

    monkeypatch.setattr(
        firebase_auth,
        "verify_id_token",
        verificar_token,
    )

    monkeypatch.setattr(
        firebase_firestore,
        "transactional",
        lambda funcao: funcao,
    )

    monkeypatch.setattr(
        loja_express,
        "obter_app_firebase",
        lambda: object(),
    )

    monkeypatch.setattr(
        loja_express,
        "obter_firestore_client",
        lambda: banco,
    )

    monkeypatch.setattr(
        loja_express,
        "obter_server_timestamp",
        lambda: "timestamp-teste",
    )

    with TestClient(app) as cliente:
        yield cliente, banco, chamadas_validacao


def cabecalho(token):
    return {"Authorization": f"Bearer {token}"}


# ============================================================
# AUTENTICAÇÃO
# ============================================================

def test_rejeitar_requisicao_sem_token(ambiente_firebase):
    cliente, _, _ = ambiente_firebase

    resposta = cliente.get("/integracao/loja-express/me")

    assert resposta.status_code == 401


@pytest.mark.parametrize(
    "token",
    ["token-invalido", "token-expirado", "token-revogado"],
)
def test_rejeitar_token_invalido_expirado_ou_revogado(
    ambiente_firebase,
    token,
):
    cliente, _, chamadas = ambiente_firebase

    resposta = cliente.get(
        "/integracao/loja-express/me",
        headers=cabecalho(token),
    )

    assert resposta.status_code == 401
    assert chamadas[-1][1]["check_revoked"] is True


def test_rejeitar_token_vazio(ambiente_firebase):
    cliente, _, _ = ambiente_firebase

    resposta = cliente.get(
        "/integracao/loja-express/me",
        headers={"Authorization": "Bearer "},
    )

    assert resposta.status_code == 401


def test_rejeitar_usuario_sem_perfil_firestore(ambiente_firebase):
    cliente, _, _ = ambiente_firebase

    resposta = cliente.get(
        "/integracao/loja-express/me",
        headers=cabecalho("token-sem-perfil"),
    )

    assert resposta.status_code == 403


def test_rejeitar_usuario_inativo(ambiente_firebase):
    cliente, _, _ = ambiente_firebase

    resposta = cliente.get(
        "/integracao/loja-express/me",
        headers=cabecalho("token-inativo"),
    )

    assert resposta.status_code == 403


def test_rejeitar_perfil_invalido(ambiente_firebase):
    cliente, banco, _ = ambiente_firebase

    banco.usuarios["uid-sem-perfil"] = {
        "nome": "Usuário com Perfil Inválido",
        "perfil": "desconhecido",
        "ativo": True,
    }

    resposta = cliente.get(
        "/integracao/loja-express/me",
        headers=cabecalho("token-sem-perfil"),
    )

    assert resposta.status_code == 403


@pytest.mark.parametrize(
    "token, perfil",
    [
        ("token-admin", "admin"),
        ("token-cliente", "cliente"),
        ("token-entregador", "entregador"),
    ],
)
def test_perfis_validos_consultam_proprio_perfil(
    ambiente_firebase,
    token,
    perfil,
):
    cliente, _, _ = ambiente_firebase

    resposta = cliente.get(
        "/integracao/loja-express/me",
        headers=cabecalho(token),
    )

    assert resposta.status_code == 200
    assert resposta.json()["perfil"] == perfil


def test_endpoint_me_nao_expoe_campos_nao_publicos(ambiente_firebase):
    cliente, banco, _ = ambiente_firebase

    banco.usuarios["uid-cliente"]["senha_hash"] = "nao-deve-aparecer"
    banco.usuarios["uid-cliente"]["token_privado"] = "segredo"

    resposta = cliente.get(
        "/integracao/loja-express/me",
        headers=cabecalho("token-cliente"),
    )

    assert resposta.status_code == 200

    usuario = resposta.json()["usuario"]

    assert "senha_hash" not in usuario
    assert "token_privado" not in usuario
    assert usuario["nome"] == "Cliente de Teste"


# ============================================================
# AUTORIZAÇÃO ADMINISTRATIVA
# ============================================================

@pytest.mark.parametrize(
    "token",
    ["token-cliente", "token-entregador"],
)
def test_cliente_e_entregador_nao_listam_entregadores(
    ambiente_firebase,
    token,
):
    cliente, _, _ = ambiente_firebase

    resposta = cliente.get(
        "/integracao/loja-express/entregadores/disponiveis",
        headers=cabecalho(token),
    )

    assert resposta.status_code == 403


def test_administrador_pode_listar_entregadores(ambiente_firebase):
    cliente, _, _ = ambiente_firebase

    resposta = cliente.get(
        "/integracao/loja-express/entregadores/disponiveis",
        headers=cabecalho("token-admin"),
    )

    assert resposta.status_code == 200
    assert isinstance(resposta.json(), list)


@pytest.mark.parametrize(
    "token",
    ["token-cliente", "token-entregador"],
)
def test_nao_admin_nao_pode_criar_entregador(ambiente_firebase, token):
    cliente, _, _ = ambiente_firebase

    resposta = cliente.post(
        "/integracao/loja-express/entregadores",
        json={
            "nome": "Entregador Teste",
            "email": "entregador@teste.com",
            "senha": "SenhaTeste123",
            "telefone": "86999999999",
        },
        headers=cabecalho(token),
    )

    assert resposta.status_code == 403


# ============================================================
# AUTORIZAÇÃO PARA CRIAR PEDIDOS
# ============================================================

@pytest.mark.parametrize(
    "token",
    ["token-admin", "token-entregador"],
)
def test_admin_e_entregador_nao_criam_pedido(ambiente_firebase, token):
    cliente, _, _ = ambiente_firebase

    resposta = cliente.post(
        "/integracao/loja-express/pedidos",
        json={
            "itens": [{"produto_id": 1, "quantidade": 1}],
            "latitude": -5.08,
            "longitude": -42.80,
            "endereco": "Rua de Teste, Teresina",
        },
        headers=cabecalho(token),
    )

    assert resposta.status_code == 403


# ============================================================
# ISOLAMENTO DE PEDIDOS POR CLIENTE E ENTREGADOR
# ============================================================

def preparar_pedidos_teste(banco):
    banco.pedidos.update({
        "pedido-cliente-1": {
            "clienteUid": "uid-cliente",
            "entregadorUid": "uid-entregador",
            "status": "Atribuído",
        },
        "pedido-cliente-2": {
            "clienteUid": "uid-cliente-2",
            "entregadorUid": "uid-entregador-2",
            "status": "Atribuído",
        },
        "pedido-sem-entregador": {
            "clienteUid": "uid-cliente",
            "status": "Recebido",
        },
    })


def test_cliente_lista_somente_seus_pedidos(ambiente_firebase):
    cliente, banco, _ = ambiente_firebase

    preparar_pedidos_teste(banco)

    resposta = cliente.get(
        "/integracao/loja-express/pedidos",
        headers=cabecalho("token-cliente"),
    )

    assert resposta.status_code == 200

    ids = {pedido["pedido_id"] for pedido in resposta.json()}

    assert ids == {
        "pedido-cliente-1",
        "pedido-sem-entregador",
    }


def test_entregador_lista_somente_pedidos_atribuidos_a_ele(
    ambiente_firebase,
):
    cliente, banco, _ = ambiente_firebase

    preparar_pedidos_teste(banco)

    resposta = cliente.get(
        "/integracao/loja-express/pedidos",
        headers=cabecalho("token-entregador"),
    )

    assert resposta.status_code == 200

    ids = {pedido["pedido_id"] for pedido in resposta.json()}

    assert ids == {"pedido-cliente-1"}


def test_cliente_nao_consulta_pedido_de_outro_cliente(ambiente_firebase):
    cliente, banco, _ = ambiente_firebase

    preparar_pedidos_teste(banco)

    resposta = cliente.get(
        "/integracao/loja-express/pedidos/pedido-cliente-2",
        headers=cabecalho("token-cliente"),
    )

    assert resposta.status_code == 403


def test_entregador_nao_consulta_pedido_de_outro_entregador(
    ambiente_firebase,
):
    cliente, banco, _ = ambiente_firebase

    preparar_pedidos_teste(banco)

    resposta = cliente.get(
        "/integracao/loja-express/pedidos/pedido-cliente-2",
        headers=cabecalho("token-entregador"),
    )

    assert resposta.status_code == 403


def test_admin_pode_consultar_pedido_de_qualquer_cliente(ambiente_firebase):
    cliente, banco, _ = ambiente_firebase

    preparar_pedidos_teste(banco)

    resposta = cliente.get(
        "/integracao/loja-express/pedidos/pedido-cliente-2",
        headers=cabecalho("token-admin"),
    )

    assert resposta.status_code == 200


# ============================================================
# ATRIBUIÇÃO E DESATIVAÇÃO DE ENTREGADORES
# ============================================================

def test_admin_pode_atribuir_pedido_a_entregador_disponivel(
    ambiente_firebase,
):
    cliente, banco, _ = ambiente_firebase

    banco.pedidos["pedido-novo"] = {
        "clienteUid": "uid-cliente",
        "status": "Recebido",
    }

    resposta = cliente.patch(
        "/integracao/loja-express/pedidos/pedido-novo/atribuir",
        json={"entregador_uid": "uid-entregador"},
        headers=cabecalho("token-admin"),
    )

    assert resposta.status_code == 200
    assert banco.pedidos["pedido-novo"]["entregadorUid"] == "uid-entregador"
    assert banco.pedidos["pedido-novo"]["status"] == "Atribuído"
    assert banco.usuarios["uid-entregador"]["disponivel"] is False


def test_admin_nao_atribui_entregador_indisponivel(ambiente_firebase):
    cliente, banco, _ = ambiente_firebase

    banco.pedidos["pedido-novo"] = {"status": "Recebido"}
    banco.usuarios["uid-entregador"]["disponivel"] = False

    resposta = cliente.patch(
        "/integracao/loja-express/pedidos/pedido-novo/atribuir",
        json={"entregador_uid": "uid-entregador"},
        headers=cabecalho("token-admin"),
    )

    assert resposta.status_code == 409
    assert "entregadorUid" not in banco.pedidos["pedido-novo"]


def test_admin_nao_atribui_entregador_inativo(ambiente_firebase):
    cliente, banco, _ = ambiente_firebase

    banco.pedidos["pedido-novo"] = {"status": "Recebido"}
    banco.usuarios["uid-entregador"]["ativo"] = False

    resposta = cliente.patch(
        "/integracao/loja-express/pedidos/pedido-novo/atribuir",
        json={"entregador_uid": "uid-entregador"},
        headers=cabecalho("token-admin"),
    )

    assert resposta.status_code == 409


def test_admin_nao_desativa_entregador_com_entrega_em_andamento(
    ambiente_firebase,
):
    cliente, banco, _ = ambiente_firebase

    banco.usuarios["uid-entregador"]["disponivel"] = False

    resposta = cliente.patch(
        "/integracao/loja-express/entregadores/uid-entregador/ativo",
        json={"ativo": False},
        headers=cabecalho("token-admin"),
    )

    assert resposta.status_code == 409
    assert banco.usuarios["uid-entregador"]["ativo"] is True


def test_admin_pode_desativar_entregador_disponivel(ambiente_firebase):
    cliente, banco, _ = ambiente_firebase

    resposta = cliente.patch(
        "/integracao/loja-express/entregadores/uid-entregador/ativo",
        json={"ativo": False},
        headers=cabecalho("token-admin"),
    )

    assert resposta.status_code == 200
    assert banco.usuarios["uid-entregador"]["ativo"] is False


def test_cliente_nao_pode_desativar_entregador(ambiente_firebase):
    cliente, banco, _ = ambiente_firebase

    resposta = cliente.patch(
        "/integracao/loja-express/entregadores/uid-entregador/ativo",
        json={"ativo": False},
        headers=cabecalho("token-cliente"),
    )

    assert resposta.status_code == 403
    assert banco.usuarios["uid-entregador"]["ativo"] is True


# ============================================================
# AUTORIZAÇÃO E TRANSIÇÕES DO STATUS DA ENTREGA
# ============================================================

@pytest.mark.parametrize(
    "token",
    ["token-admin", "token-cliente"],
)
def test_admin_e_cliente_nao_atualizam_status_entrega(
    ambiente_firebase,
    token,
):
    cliente, _, _ = ambiente_firebase

    resposta = cliente.patch(
        "/integracao/loja-express/pedidos/pedido-teste/status",
        json={"status": "Aceito"},
        headers=cabecalho(token),
    )

    assert resposta.status_code == 403


def test_entregador_nao_altera_pedido_de_outro_entregador(
    ambiente_firebase,
):
    cliente, banco, _ = ambiente_firebase

    banco.pedidos["pedido-de-outro"] = {
        "entregadorUid": "uid-entregador-2",
        "status": "Atribuído",
    }

    resposta = cliente.patch(
        "/integracao/loja-express/pedidos/pedido-de-outro/status",
        json={"status": "Aceito"},
        headers=cabecalho("token-entregador"),
    )

    assert resposta.status_code == 403
    assert banco.pedidos["pedido-de-outro"]["status"] == "Atribuído"


def test_entregador_atualiza_status_do_proprio_pedido(ambiente_firebase):
    cliente, banco, _ = ambiente_firebase

    banco.pedidos["pedido-proprio"] = {
        "entregadorUid": "uid-entregador",
        "status": "Atribuído",
    }

    resposta = cliente.patch(
        "/integracao/loja-express/pedidos/pedido-proprio/status",
        json={"status": "Aceito"},
        headers=cabecalho("token-entregador"),
    )

    assert resposta.status_code == 200
    assert banco.pedidos["pedido-proprio"]["status"] == "Aceito"


def test_entregador_nao_pula_etapas_da_entrega(ambiente_firebase):
    cliente, banco, _ = ambiente_firebase

    banco.pedidos["pedido-proprio"] = {
        "entregadorUid": "uid-entregador",
        "status": "Atribuído",
    }

    resposta = cliente.patch(
        "/integracao/loja-express/pedidos/pedido-proprio/status",
        json={"status": "Entregue"},
        headers=cabecalho("token-entregador"),
    )

    assert resposta.status_code == 409
    assert banco.pedidos["pedido-proprio"]["status"] == "Atribuído"


def test_entrega_concluida_libera_entregador(ambiente_firebase):
    cliente, banco, _ = ambiente_firebase

    banco.pedidos["pedido-proprio"] = {
        "entregadorUid": "uid-entregador",
        "status": "Saiu para entrega",
    }

    banco.usuarios["uid-entregador"]["disponivel"] = False

    resposta = cliente.patch(
        "/integracao/loja-express/pedidos/pedido-proprio/status",
        json={"status": "Entregue"},
        headers=cabecalho("token-entregador"),
    )

    assert resposta.status_code == 200
    assert banco.pedidos["pedido-proprio"]["status"] == "Entregue"
    assert banco.usuarios["uid-entregador"]["disponivel"] is True
    assert (
        banco.usuarios["uid-entregador"]["ultimoPedidoEntregueId"]
        == "pedido-proprio"
    )
