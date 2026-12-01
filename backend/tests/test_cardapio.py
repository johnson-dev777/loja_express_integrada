
import pytest
from fastapi.testclient import TestClient
from sqlmodel import Session, select

from app.main import app
from app.database import engine
from app.models.cliente import Cliente, UserRole


# ============================================================
# CLIENTE HTTP DE TESTES
# ============================================================

@pytest.fixture(scope="session")
def cliente():
    """
    Mantém um TestClient durante a execução da suíte.
    O context manager executa o lifespan da aplicação.
    """
    with TestClient(app) as c:
        yield c


# ============================================================
# USUÁRIO LOGISTA PARA TESTES
# ============================================================

@pytest.fixture(scope="session")
def cabecalho_logista(cliente):
    """
    Cria ou reutiliza um logista exclusivo para os testes.

    As rotas protegidas do cardápio exigem X-Cliente-Id
    e verificam se o usuário possui perfil LOGISTA.
    """

    nome_logista = "Logista Testes Automatizados"

    with Session(engine) as sessao:
        logista = sessao.exec(
            select(Cliente).where(
                Cliente.nome == nome_logista,
                Cliente.role == UserRole.LOGISTA,
            )
        ).first()

        if logista is None:
            logista = Cliente(
                nome=nome_logista,
                endereco="Rua dos Testes, Teresina",
                cep="64000000",
                numero="100",
                telefone="86999999999",
                role=UserRole.LOGISTA,
            )

            sessao.add(logista)
            sessao.commit()
            sessao.refresh(logista)

        logista_id = logista.id

    assert logista_id is not None

    return {"X-Cliente-Id": str(logista_id)}


# ============================================================
# TESTES GERAIS
# ============================================================

def test_status_raiz(cliente):
    """Valida se a rota raiz responde com HTTP 200."""

    resposta = cliente.get("/")

    assert resposta.status_code == 200

    dados = resposta.json()

    assert "mensagem" in dados
    assert "versao" in dados


def test_listar_cardapio(cliente):
    """Valida se a listagem retorna uma lista de itens."""

    resposta = cliente.get("/cardapio/")

    assert resposta.status_code == 200

    dados = resposta.json()

    assert isinstance(dados, list)
    assert len(dados) >= 1


# ============================================================
# TESTE DE CRIAÇÃO E CONSULTA
# ============================================================

def test_criar_e_consultar_item(cliente, cabecalho_logista):
    """Cria um item como logista e consulta o item criado."""

    novo_item = {
        "nome": "Bolo de Rolo com Sorvete",
        "descricao": (
            "Fatia de bolo de rolo pernambucano "
            "acompanhada de sorvete de creme."
        ),
        "preco": 16.50,
        "categoria": "Sobremesas",
        "disponivel": True,
        "tempo_preparo_minutos": 10,
    }

    resposta_post = cliente.post(
        "/cardapio/",
        json=novo_item,
        headers=cabecalho_logista,
    )

    assert resposta_post.status_code == 201

    item_criado = resposta_post.json()

    assert "id" in item_criado
    assert item_criado["nome"] == novo_item["nome"]
    assert item_criado["tempo_preparo_minutos"] == 10

    assert item_criado["criador_id"] == int(
        cabecalho_logista["X-Cliente-Id"]
    )

    item_id = item_criado["id"]

    resposta_get = cliente.get(f"/cardapio/{item_id}")

    assert resposta_get.status_code == 200

    item_buscado = resposta_get.json()

    assert item_buscado["id"] == item_id
    assert item_buscado["preco"] == 16.50
    assert item_buscado["tempo_preparo_minutos"] == 10


# ============================================================
# TESTE DE DISPONIBILIDADE
# ============================================================

def test_alternar_disponibilidade(cliente, cabecalho_logista):
    """
    Cria um item pertencente ao logista e altera sua disponibilidade.

    Não utiliza o item 1 do seed, pois ele pode não pertencer
    ao usuário autenticado.
    """

    novo_item = {
        "nome": "Suco para Teste",
        "descricao": "Item criado para testar disponibilidade.",
        "preco": 8.00,
        "categoria": "Bebidas",
        "disponivel": True,
    }

    resposta_post = cliente.post(
        "/cardapio/",
        json=novo_item,
        headers=cabecalho_logista,
    )

    assert resposta_post.status_code == 201

    item_id = resposta_post.json()["id"]

    resposta_antes = cliente.get(f"/cardapio/{item_id}")

    assert resposta_antes.status_code == 200

    status_anterior = resposta_antes.json()["disponivel"]

    resposta_patch = cliente.patch(
        f"/cardapio/{item_id}/disponibilidade",
        headers=cabecalho_logista,
    )

    assert resposta_patch.status_code == 200

    assert resposta_patch.json()["disponivel"] is not status_anterior


# ============================================================
# TESTE DE ITEM INEXISTENTE
# ============================================================

def test_item_nao_encontrado_retorna_404(cliente):
    """Valida a resposta para um item inexistente."""

    resposta = cliente.get("/cardapio/999999")

    assert resposta.status_code == 404
    assert "detail" in resposta.json()


# ============================================================
# TESTE DE ATUALIZAÇÃO E EXCLUSÃO
# ============================================================

def test_atualizar_e_excluir_item(cliente, cabecalho_logista):
    """
    Cria, atualiza e exclui um item pertencente ao logista.
    """

    item = {
        "nome": "Item Temporario",
        "descricao": "Item criado para testes automatizados.",
        "preco": 5.00,
        "categoria": "Bebidas",
        "disponivel": True,
    }

    resposta_post = cliente.post(
        "/cardapio/",
        json=item,
        headers=cabecalho_logista,
    )

    assert resposta_post.status_code == 201

    item_id = resposta_post.json()["id"]

    # Atualização
    resposta_put = cliente.put(
        f"/cardapio/{item_id}",
        json={
            "preco": 7.50,
            "nome": "Item Atualizado",
        },
        headers=cabecalho_logista,
    )

    assert resposta_put.status_code == 200
    assert resposta_put.json()["preco"] == 7.50
    assert resposta_put.json()["nome"] == "Item Atualizado"

    # Exclusão
    resposta_delete = cliente.delete(
        f"/cardapio/{item_id}",
        headers=cabecalho_logista,
    )

    assert resposta_delete.status_code == 204

    # Confirmação da exclusão
    resposta_consulta = cliente.get(f"/cardapio/{item_id}")

    assert resposta_consulta.status_code == 404
