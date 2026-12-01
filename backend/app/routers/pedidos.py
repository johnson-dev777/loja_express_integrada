"""Rotas do fluxo didático de pedidos em SQLite.

Este fluxo legado usa X-Cliente-Id e permanece separado do fluxo Loja Express,
que autentica pelo Firebase ID token e grava na coleção Firestore pedidos.
"""

from fastapi import APIRouter, Depends, HTTPException, status
from sqlmodel import Session, select

from app.database import obter_sessao
from app.dependencies import obter_cliente_autenticado
from app.models.cliente import Cliente
from app.models.item_cardapio import ItemCardapio
from app.models.item_pedido import (
    ItemPedido,
    ItemPedidoCreate,
    ItemPedidoUpdate,
    ItemPedidoResponse,
)
from app.models.pedido import (
    Pedido,
    PedidoCreate,
    PedidoUpdateStatus,
    PedidoResponse,
    PedidoListResponse,
    StatusPedido,
)

router = APIRouter(prefix="/pedidos", tags=["Pedidos e Sub-Recursos"])


def verificar_autorizacao_pedido(pedido: Pedido, cliente: Cliente) -> None:
    if pedido.cliente_id != cliente.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=f"Acesso negado: o pedido ID={pedido.id} pertence a outro cliente.",
        )


def recalcular_total_pedido(pedido: Pedido, sessao: Session) -> float:
    itens = sessao.exec(
        select(ItemPedido).where(ItemPedido.pedido_id == pedido.id)
    ).all()
    pedido.valor_total = round(
        sum(item.preco_unitario * item.quantidade for item in itens), 2
    )
    sessao.add(pedido)
    return pedido.valor_total


def montar_item_response(item: ItemPedido, sessao: Session) -> ItemPedidoResponse:
    prato = sessao.get(ItemCardapio, item.item_cardapio_id)
    return ItemPedidoResponse(
        id=item.id,
        pedido_id=item.pedido_id,
        item_cardapio_id=item.item_cardapio_id,
        nome_item=prato.nome if prato else "Item do Cardápio",
        preco_unitario=item.preco_unitario,
        quantidade=item.quantidade,
        observacao=item.observacao,
        subtotal=round(item.preco_unitario * item.quantidade, 2),
    )


def montar_pedido_response(pedido: Pedido, sessao: Session) -> PedidoResponse:
    itens = sessao.exec(
        select(ItemPedido).where(ItemPedido.pedido_id == pedido.id)
    ).all()
    return PedidoResponse(
        id=pedido.id,
        cliente_id=pedido.cliente_id,
        data_hora=pedido.data_hora,
        status=pedido.status,
        observacoes=pedido.observacoes,
        valor_total=pedido.valor_total,
        itens=[montar_item_response(item, sessao) for item in itens],
    )


def obter_pedido_do_cliente(pedido_id: int, cliente: Cliente, sessao: Session) -> Pedido:
    pedido = sessao.get(Pedido, pedido_id)
    if not pedido:
        raise HTTPException(status_code=404, detail=f"Pedido ID={pedido_id} não encontrado.")
    verificar_autorizacao_pedido(pedido, cliente)
    return pedido


def obter_prato_disponivel(item_cardapio_id: int, sessao: Session) -> ItemCardapio:
    prato = sessao.get(ItemCardapio, item_cardapio_id)
    if not prato:
        raise HTTPException(
            status_code=404,
            detail=f"Item de cardápio ID={item_cardapio_id} não encontrado.",
        )
    if not prato.disponivel:
        raise HTTPException(
            status_code=400,
            detail=f"O item '{prato.nome}' está indisponível para pedidos.",
        )
    return prato


@router.post("/", response_model=PedidoResponse, status_code=status.HTTP_201_CREATED)
def criar_pedido(
    dados: PedidoCreate,
    cliente: Cliente = Depends(obter_cliente_autenticado),
    sessao: Session = Depends(obter_sessao),
):
    """Valida todos os itens antes de gravar pedido e itens em uma transação."""
    pratos = []
    for item_in in dados.itens:
        pratos.append((item_in, obter_prato_disponivel(item_in.item_cardapio_id, sessao)))

    pedido = Pedido(
        cliente_id=cliente.id,
        observacoes=dados.observacoes,
        status=StatusPedido.CRIADO,
        valor_total=0.0,
    )
    try:
        sessao.add(pedido)
        sessao.flush()
        for item_in, prato in pratos:
            sessao.add(ItemPedido(
                pedido_id=pedido.id,
                item_cardapio_id=prato.id,
                quantidade=item_in.quantidade,
                observacao=item_in.observacao,
                preco_unitario=prato.preco,
            ))
        sessao.flush()
        recalcular_total_pedido(pedido, sessao)
        sessao.commit()
        sessao.refresh(pedido)
    except Exception:
        sessao.rollback()
        raise
    return montar_pedido_response(pedido, sessao)


@router.get("/", response_model=list[PedidoListResponse])
def listar_pedidos(
    cliente: Cliente = Depends(obter_cliente_autenticado),
    sessao: Session = Depends(obter_sessao),
):
    pedidos = sessao.exec(
        select(Pedido)
        .where(Pedido.cliente_id == cliente.id)
        .order_by(Pedido.id.desc())
    ).all()
    resposta = []
    for pedido in pedidos:
        total_itens = len(sessao.exec(
            select(ItemPedido).where(ItemPedido.pedido_id == pedido.id)
        ).all())
        resposta.append(PedidoListResponse(
            id=pedido.id,
            cliente_id=pedido.cliente_id,
            data_hora=pedido.data_hora,
            status=pedido.status,
            valor_total=pedido.valor_total,
            total_itens=total_itens,
        ))
    return resposta


@router.get("/{pedido_id}", response_model=PedidoResponse)
def obter_pedido(
    pedido_id: int,
    cliente: Cliente = Depends(obter_cliente_autenticado),
    sessao: Session = Depends(obter_sessao),
):
    pedido = obter_pedido_do_cliente(pedido_id, cliente, sessao)
    return montar_pedido_response(pedido, sessao)


@router.patch("/{pedido_id}/status", response_model=PedidoResponse)
def atualizar_status_pedido(
    pedido_id: int,
    dados: PedidoUpdateStatus,
    cliente: Cliente = Depends(obter_cliente_autenticado),
    sessao: Session = Depends(obter_sessao),
):
    pedido = obter_pedido_do_cliente(pedido_id, cliente, sessao)
    # O cliente só pode cancelar; os demais estados pertencem à operação da loja.
    if dados.status != StatusPedido.CANCELADO:
        raise HTTPException(
            status_code=403,
            detail="O cliente só pode solicitar o cancelamento do pedido.",
        )
    if pedido.status not in [StatusPedido.CRIADO, StatusPedido.CONFIRMADO]:
        raise HTTPException(
            status_code=400,
            detail=f"Não é permitido cancelar pedido no status '{pedido.status}'.",
        )
    pedido.status = StatusPedido.CANCELADO
    sessao.add(pedido)
    sessao.commit()
    sessao.refresh(pedido)
    return montar_pedido_response(pedido, sessao)


@router.delete("/{pedido_id}", status_code=status.HTTP_204_NO_CONTENT)
def remover_pedido(
    pedido_id: int,
    cliente: Cliente = Depends(obter_cliente_autenticado),
    sessao: Session = Depends(obter_sessao),
):
    pedido = obter_pedido_do_cliente(pedido_id, cliente, sessao)
    if pedido.status not in [StatusPedido.CRIADO, StatusPedido.CANCELADO]:
        raise HTTPException(
            status_code=400,
            detail=f"Apenas pedidos CRIADO ou CANCELADO podem ser excluídos. Status atual: {pedido.status}.",
        )
    sessao.delete(pedido)
    sessao.commit()
    return None


@router.get("/{pedido_id}/itens", response_model=list[ItemPedidoResponse])
def listar_itens_pedido(
    pedido_id: int,
    cliente: Cliente = Depends(obter_cliente_autenticado),
    sessao: Session = Depends(obter_sessao),
):
    pedido = obter_pedido_do_cliente(pedido_id, cliente, sessao)
    itens = sessao.exec(select(ItemPedido).where(ItemPedido.pedido_id == pedido.id)).all()
    return [montar_item_response(item, sessao) for item in itens]


@router.post(
    "/{pedido_id}/itens",
    response_model=ItemPedidoResponse,
    status_code=status.HTTP_201_CREATED,
)
def adicionar_item_ao_pedido(
    pedido_id: int,
    dados: ItemPedidoCreate,
    cliente: Cliente = Depends(obter_cliente_autenticado),
    sessao: Session = Depends(obter_sessao),
):
    pedido = obter_pedido_do_cliente(pedido_id, cliente, sessao)
    if pedido.status not in [StatusPedido.CRIADO, StatusPedido.CONFIRMADO]:
        raise HTTPException(status_code=400, detail="Não é permitido alterar os itens deste pedido.")
    prato = obter_prato_disponivel(dados.item_cardapio_id, sessao)
    item = ItemPedido(
        pedido_id=pedido.id,
        item_cardapio_id=prato.id,
        quantidade=dados.quantidade,
        observacao=dados.observacao,
        preco_unitario=prato.preco,
    )
    try:
        sessao.add(item)
        sessao.flush()
        recalcular_total_pedido(pedido, sessao)
        sessao.commit()
        sessao.refresh(item)
        sessao.refresh(pedido)
    except Exception:
        sessao.rollback()
        raise
    return montar_item_response(item, sessao)


@router.get("/{pedido_id}/itens/{item_id}", response_model=ItemPedidoResponse)
def obter_item_do_pedido(
    pedido_id: int,
    item_id: int,
    cliente: Cliente = Depends(obter_cliente_autenticado),
    sessao: Session = Depends(obter_sessao),
):
    obter_pedido_do_cliente(pedido_id, cliente, sessao)
    item = sessao.get(ItemPedido, item_id)
    if not item or item.pedido_id != pedido_id:
        raise HTTPException(status_code=404, detail="Item não encontrado neste pedido.")
    return montar_item_response(item, sessao)


@router.put("/{pedido_id}/itens/{item_id}", response_model=ItemPedidoResponse)
def atualizar_item_do_pedido(
    pedido_id: int,
    item_id: int,
    dados: ItemPedidoUpdate,
    cliente: Cliente = Depends(obter_cliente_autenticado),
    sessao: Session = Depends(obter_sessao),
):
    pedido = obter_pedido_do_cliente(pedido_id, cliente, sessao)
    if pedido.status not in [StatusPedido.CRIADO, StatusPedido.CONFIRMADO]:
        raise HTTPException(status_code=400, detail="Não é permitido alterar os itens deste pedido.")
    item = sessao.get(ItemPedido, item_id)
    if not item or item.pedido_id != pedido_id:
        raise HTTPException(status_code=404, detail="Item não encontrado neste pedido.")
    for campo, valor in dados.model_dump(exclude_unset=True).items():
        setattr(item, campo, valor)
    try:
        sessao.add(item)
        recalcular_total_pedido(pedido, sessao)
        sessao.commit()
        sessao.refresh(item)
        sessao.refresh(pedido)
    except Exception:
        sessao.rollback()
        raise
    return montar_item_response(item, sessao)


@router.delete("/{pedido_id}/itens/{item_id}", status_code=status.HTTP_204_NO_CONTENT)
def remover_item_do_pedido(
    pedido_id: int,
    item_id: int,
    cliente: Cliente = Depends(obter_cliente_autenticado),
    sessao: Session = Depends(obter_sessao),
):
    pedido = obter_pedido_do_cliente(pedido_id, cliente, sessao)
    if pedido.status not in [StatusPedido.CRIADO, StatusPedido.CONFIRMADO]:
        raise HTTPException(status_code=400, detail="Não é permitido alterar os itens deste pedido.")
    item = sessao.get(ItemPedido, item_id)
    if not item or item.pedido_id != pedido_id:
        raise HTTPException(status_code=404, detail="Item não encontrado neste pedido.")
    try:
        sessao.delete(item)
        sessao.flush()
        recalcular_total_pedido(pedido, sessao)
        sessao.commit()
    except Exception:
        sessao.rollback()
        raise
    return None
