from sqlmodel import SQLModel, Field, Relationship
from typing import TYPE_CHECKING

if TYPE_CHECKING:
    from app.models.pedido import Pedido
    from app.models.item_cardapio import ItemCardapio


class ItemPedidoBase(SQLModel):
    quantidade: int = Field(ge=1)
    observacao: str | None = Field(default=None, max_length=150)
    preco_unitario: float = Field(gt=0)


class ItemPedido(ItemPedidoBase, table=True):
    __tablename__ = "itens_pedido"
    id: int | None = Field(default=None, primary_key=True)

    pedido_id: int = Field(foreign_key="pedidos.id", ondelete="CASCADE")
    pedido: "Pedido" = Relationship(back_populates="itens")

    item_cardapio_id: int = Field(foreign_key="itens_cardapio.id")
    item_cardapio: "ItemCardapio" = Relationship(back_populates="itens_pedido")


class ItemPedidoCreate(SQLModel):
    item_cardapio_id: int = Field(gt=0)
    quantidade: int = Field(ge=1, le=99)
    observacao: str | None = Field(default=None, max_length=150)


class ItemPedidoCreateInline(ItemPedidoCreate):
    pass


class ItemPedidoUpdate(SQLModel):
    quantidade: int | None = Field(default=None, ge=1, le=99)
    observacao: str | None = Field(default=None, max_length=150)


class ItemPedidoResponse(SQLModel):
    id: int
    pedido_id: int
    item_cardapio_id: int
    nome_item: str
    quantidade: int
    observacao: str | None = None
    preco_unitario: float
    subtotal: float
