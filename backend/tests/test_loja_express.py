"""Testes unitários da integração segura de pedidos Loja Express."""

import pytest
from pydantic import ValidationError
from decimal import Decimal

from app.routers.loja_express import (
    ItemPedidoEntrada,
    PedidoLojaEntrada,
    preparar_itens_e_total,
)


class SnapshotFake:
    def __init__(self, dados=None):
        self.exists = dados is not None
        self._dados = dados or {}

    def to_dict(self):
        return dict(self._dados)


class ReferenciaDocumentoFake:
    def __init__(self, dados):
        self.dados = dados

    def get(self):
        return SnapshotFake(self.dados)


class ConsultaFake:
    def __init__(self, documentos):
        self.documentos = documentos

    def where(self, *_args, **_kwargs):
        return self

    def limit(self, _quantidade):
        return self

    def get(self):
        return [SnapshotFake(dados) for dados in self.documentos]


class ColecaoFake:
    def __init__(self, produtos):
        self.produtos = produtos

    def document(self, documento_id):
        return ReferenciaDocumentoFake(self.produtos.get(str(documento_id)))

    def where(self, campo, operador, valor):
        assert campo == "id" and operador == "=="
        return ConsultaFake(
            [p for p in self.produtos.values() if p.get("id") == valor]
        )


class BancoFake:
    def __init__(self, produtos):
        self.produtos = produtos

    def collection(self, nome):
        assert nome == "produtos"
        return ColecaoFake(self.produtos)


@pytest.fixture

def banco_fake():
    return BancoFake(
        {
            "1": {
                "id": 1,
                "nome": "Hambúrguer",
                "descricao": "Hambúrguer artesanal",
                "preco": 25.90,
                "imagem": "hamburguer.png",
                "disponibilidade": True,
            },
            "2": {
                "id": 2,
                "nome": "Refrigerante",
                "descricao": "Lata 350 ml",
                "preco": 6.50,
                "imagem": "refri.png",
                "disponibilidade": True,
            },
            "3": {
                "id": 3,
                "nome": "Pizza esgotada",
                "preco": 40.00,
                "disponibilidade": False,
            },
        }
    )


def test_total_calculado_com_precos_do_firestore(banco_fake):
    itens = [
        ItemPedidoEntrada(produto_id=1, quantidade=2),
        ItemPedidoEntrada(produto_id=2, quantidade=1),
    ]

    produtos, total = preparar_itens_e_total(banco_fake, itens)

    assert total == Decimal("58.30")
    assert produtos[0]["preco"] == 25.90
    assert produtos[0]["quantidade"] == 2
    assert produtos[0]["subtotal"] == 51.80
    assert produtos[1]["subtotal"] == 6.50


def test_produto_indisponivel_e_rejeitado(banco_fake):
    with pytest.raises(ValueError, match="indisponível"):
        preparar_itens_e_total(
            banco_fake,
            [ItemPedidoEntrada(produto_id=3, quantidade=1)],
        )


def test_produto_inexistente_e_rejeitado(banco_fake):
    with pytest.raises(ValueError, match="não foi encontrado"):
        preparar_itens_e_total(
            banco_fake,
            [ItemPedidoEntrada(produto_id=999, quantidade=1)],
        )


def test_payload_nao_aceita_total_ou_preco_enviado_pelo_app():
    with pytest.raises(ValidationError):
        PedidoLojaEntrada.model_validate(
            {
                "itens": [{"produto_id": 1, "quantidade": 1, "preco": 0.01}],
                "latitude": -5.0,
                "longitude": -42.0,
                "endereco": "Rua de teste, 10",
                "total": 0.01,
            }
        )


def test_payload_rejeita_ids_de_produto_duplicados():
    with pytest.raises(ValidationError):
        PedidoLojaEntrada.model_validate(
            {
                "itens": [
                    {"produto_id": 1, "quantidade": 1},
                    {"produto_id": 1, "quantidade": 2},
                ],
                "latitude": -5.0,
                "longitude": -42.0,
                "endereco": "Rua de teste, 10",
            }
        )


def test_endpoint_cria_pedido_com_total_servidor_e_snapshot(monkeypatch):
    from fastapi import FastAPI
    from fastapi.testclient import TestClient
    import app.routers.loja_express as modulo

    class ReferenciaPedidoFake:
        id = "pedido-teste-123"

        def __init__(self, banco):
            self.banco = banco

        def set(self, dados):
            self.banco.pedidos.append(dados)

    class BancoComPedidosFake(BancoFake):
        def __init__(self, produtos):
            super().__init__(produtos)
            self.pedidos = []

        def collection(self, nome):
            if nome == "produtos":
                return ColecaoFake(self.produtos)
            if nome == "pedidos":
                banco = self

                class ColecaoPedidos:
                    def document(self):
                        return ReferenciaPedidoFake(banco)

                return ColecaoPedidos()
            raise AssertionError(nome)

    banco = BancoComPedidosFake(
        {
            "1": {
                "id": 1,
                "nome": "Hambúrguer",
                "descricao": "",
                "preco": 25.90,
                "imagem": "",
                "disponibilidade": True,
            }
        }
    )
    monkeypatch.setattr(modulo, "obter_server_timestamp", lambda: "timestamp-servidor")

    app = FastAPI()
    app.include_router(modulo.router)
    app.dependency_overrides[modulo.obter_cliente_firebase] = lambda: {
        "uid": "uid-cliente-teste",
        "banco": banco,
    }

    with TestClient(app) as cliente:
        resposta = cliente.post(
            "/integracao/loja-express/pedidos",
            json={
                "itens": [{"produto_id": 1, "quantidade": 2}],
                "latitude": -5.08,
                "longitude": -42.80,
                "endereco": "Rua de Teste, 100",
                "complemento": "Casa",
                "referencia": "Próximo à praça",
            },
        )

    assert resposta.status_code == 201
    assert resposta.json()["pedido_id"] == "pedido-teste-123"
    assert resposta.json()["total"] == 51.8
    assert len(banco.pedidos) == 1
    assert banco.pedidos[0]["clienteUid"] == "uid-cliente-teste"
    assert banco.pedidos[0]["total"] == 51.8
    assert banco.pedidos[0]["produtos"][0]["preco"] == 25.9
    assert banco.pedidos[0]["dataPedido"] == "timestamp-servidor"


def test_preco_invalido_e_rejeitado():
    banco = BancoFake(
        {
            "1": {
                "id": 1,
                "nome": "Produto sem preço",
                "preco": 0,
                "disponibilidade": True,
            }
        }
    )
    with pytest.raises(ValueError, match="preço"):
        preparar_itens_e_total(
            banco,
            [ItemPedidoEntrada(produto_id=1, quantidade=1)],
        )
