import 'dart:io';

import 'package:boleto_digital/services/routes/dt_service.dart';
import 'package:flutter/material.dart';

class DigitalTransferItems {
  int? id;
  int? productID;
  String? description;
  int? quantitySent;
  int? quantityReceived;

  DigitalTransferItems({
    this.id,
    required this.productID,
    required this.quantitySent,
    this.quantityReceived,
    this.description,
  });

  factory DigitalTransferItems.fromJson(Map<String, dynamic> json) =>
      DigitalTransferItems(
        id: json['digital_transfer_id'] as int?,
        productID: json['product_id'] as int?,
        quantitySent: json['quantity_sent'] as int?,
        quantityReceived: json['quantity_received'] ?? 0,
        description: json['description'] as String?,
      );

  Map<String, dynamic> toJson() => {
    'digital_transfer_id': id,
    'product_id': productID,
    'description': description,
    'quantity_sent': quantitySent,
    'quantity_received': quantityReceived,
  };
}

class DigitalTransfer {
  int? uuid;
  int? id;
  int? lojaOrigem;
  int? lojaDestino;
  String? tipoTransferencia;
  int? sendedBy;
  int? receivedBy;
  int? nfNumber;
  String? comments;
  String? status;
  // List<Map<String, dynamic>> items;
  List<DigitalTransferItems> items;
  String? createdAt;
  File? file;

  DigitalTransfer({
    this.uuid,
    this.id,
    required this.lojaOrigem,
    required this.lojaDestino,
    required this.tipoTransferencia,
    required this.sendedBy,
    this.receivedBy,
    this.nfNumber,
    this.comments,
    this.status,
    required this.items,
    this.createdAt,
    this.file,
  });

  factory DigitalTransfer.fromJson(Map<String, dynamic> json) =>
      DigitalTransfer(
        uuid: json['uuid'] as int?,
        id: json['id'] as int?,
        lojaOrigem: json['loja_origem'] as int?,
        lojaDestino: json['loja_destino'] as int?,
        tipoTransferencia: json['tipo_transferencia'] as String?,
        sendedBy: json['sended_by'] as int?,
        receivedBy: json['received_by'] as int?,
        nfNumber: json['nf_number'] as int?,
        comments: json['comments'] as String?,
        status: json['status'] as String? ?? "em_andamento",
        items: (json['items'] as List<dynamic>? ?? [])
            .map((item) => DigitalTransferItems.fromJson(item))
            .toList(),
        createdAt: json['created_at'] as String?,
      );

  Map<String, dynamic> toJson() => {
    'uuid': uuid,
    'id': id,
    'loja_origem': lojaOrigem,
    'loja_destino': lojaDestino,
    'tipo_transferencia': tipoTransferencia,
    'sended_by': sendedBy,
    'received_by': receivedBy,
    'nf_number': nfNumber,
    'comments': comments,
    'status': status,
    'items': items.map(((e) => e.toJson())).toList(),
    'created_at': createdAt,
  };
}

class TransferProvider extends ChangeNotifier {
  DigitalTransfer? _transfer;

  DigitalTransfer? get transfer => _transfer;

  void setReceiveTransfer(DigitalTransfer value) {
    if (transfer != null) {
      clear();
      notifyListeners();
    }

    _transfer = value;

    notifyListeners();
  }

  void setHistoryTransfer(DigitalTransfer value) {
    if (transfer != null) {
      clear();
      notifyListeners();
    }

    _transfer = value;

    notifyListeners();
  }

  Future<void> setTransfer(
    DigitalTransfer value,
    String accessToken,
    int branchID,
  ) async {
    if (_transfer != null) {
      if (_transfer!.lojaDestino != value.lojaDestino) {
        _transfer!.lojaDestino = value.lojaDestino;
      }

      if (_transfer!.tipoTransferencia != value.tipoTransferencia) {
        _transfer!.tipoTransferencia = value.tipoTransferencia;
      }

      return;
    }

    final data = await DigitalTransferService().listLastMovimentacao(
      accessToken: accessToken,
      branchID: branchID,
    );

    final lastTransferID = _parseTransferID(data["transfer_id"]);
    final lastTransferUUID = _parseTransferID(data["transfer_uuid"]);

    if (lastTransferID == null ||
        lastTransferUUID == null ||
        lastTransferID < 0 ||
        lastTransferUUID < 0) {
      throw StateError(
        'Não foi possível obter os identificadores da última movimentação. Tente novamente.',
      );
    }

    value.id = lastTransferID + 1;
    value.uuid = lastTransferUUID + 1;
    _transfer = value;
    notifyListeners();
  }

  int? _parseTransferID(dynamic value) => switch (value) {
    int id => id,
    String id => int.tryParse(id),
    _ => null,
  };

  void addItem(int productID, String? description) {
    if (_transfer == null) return;

    final index = _transfer!.items.indexWhere(
      (item) => item.productID == productID,
    );

    if (index != -1) {
      _transfer!.items[index].quantitySent =
          (_transfer!.items[index].quantitySent ?? 0) + 1;
    } else {
      _transfer!.items.add(
        DigitalTransferItems(
          id: _transfer!.uuid,
          productID: productID,
          description: description,
          quantitySent: 1,
          quantityReceived: 0,
        ),
      );
    }

    notifyListeners();
  }

  String addReceivedItem(int productID) {
    if (_transfer == null) return "";

    final index = _transfer!.items.indexWhere(
      (item) => item.productID == productID,
    );

    if (index != -1) {
      _transfer!.items[index].quantityReceived =
          (_transfer!.items[index].quantityReceived ?? 0) + 1;

      notifyListeners();
    } else {
      return "Produto não encontrado no envio!";
    }

    return "";
  }

  Future<bool> addHistoryItem({
    required int productID,
    required String accessToken,
  }) async {
    if (_transfer == null || _transfer!.uuid == null) {
      print("OBJETO VAZIO");
      return false;
    }

    if (_transfer!.status != "em_andamento") return false;

    final index = _transfer!.items.indexWhere(
      (item) => item.productID == productID,
    );

    if (index == -1) return false;

    final currentyQuantity = _transfer!.items[index].quantitySent ?? 0;

    final newQuantity = currentyQuantity + 1;

    final result = await DigitalTransferService().updateMovimentacaoItems(
      accessToken: accessToken,
      transferID: transfer!.uuid!,
      digitalItems: [
        DigitalTransferItems(
          id: transfer!.uuid,
          productID: productID,
          quantitySent: newQuantity,
          quantityReceived: _transfer!.items[index].quantityReceived ?? 0,
        ),
      ],
      model: "send",
    );

    if (!result.success) return false;

    _transfer!.items[index].quantitySent = newQuantity;

    notifyListeners();

    return true;
  }

  void subItem(int productID) {
    if (_transfer == null) return;

    final index = _transfer!.items.indexWhere(
      (item) => item.productID == productID,
    );

    if (index != -1) {
      _transfer!.items[index].quantitySent =
          (_transfer!.items[index].quantitySent ?? 0) - 1;
    }

    notifyListeners();
  }

  void subReceivedItem(int productID) {
    if (_transfer == null) return;

    final index = _transfer!.items.indexWhere(
      (item) => item.productID == productID,
    );

    if (index != -1) {
      int quantityReceived = _transfer!.items[index].quantityReceived ?? 0;

      if (quantityReceived > 0) {
        _transfer!.items[index].quantityReceived = quantityReceived - 1;
      }
    }

    notifyListeners();
  }

  Future<bool> subHistoryItem({
    required int productID,
    required String accessToken,
  }) async {
    if (_transfer == null || _transfer!.uuid == null) return false;

    if (_transfer!.status != "em_andamento") return false;

    final index = _transfer!.items.indexWhere(
      (item) => item.productID == productID,
    );

    if (index == -1) return false;

    final currentyQuantity = _transfer!.items[index].quantitySent ?? 0;

    final newQuantity = currentyQuantity - 1;

    if (newQuantity < 0) return false;

    final result = await DigitalTransferService().updateMovimentacaoItems(
      accessToken: accessToken,
      transferID: transfer!.uuid!,
      digitalItems: [
        DigitalTransferItems(
          id: transfer!.uuid,
          productID: productID,
          quantitySent: newQuantity,
          quantityReceived: _transfer!.items[index].quantityReceived ?? 0,
        ),
      ],
      model: "send",
    );

    if (!result.success) return false;

    _transfer!.items[index].quantitySent = newQuantity;

    notifyListeners();

    return true;
  }

  bool removeItem(int productID) {
    if (_transfer == null) return false;

    final index = _transfer!.items.indexWhere(
      (item) => item.productID == productID,
    );

    if (index == -1) {
      return false;
    }

    _transfer!.items.removeAt(index);

    notifyListeners();

    return true;
  }

  Future<bool> removeHistoryItem({
    required int productID,
    required int transferID,
    required String accessToken,
  }) async {
    if (_transfer == null || _transfer!.uuid == null) return false;

    if (_transfer!.status != "em_andamento") return false;

    final index = _transfer!.items.indexWhere(
      (item) => item.productID == productID,
    );

    if (index == -1) return false;

    final result = await DigitalTransferService().deleteMovimentacaoItem(
      transferID: transferID,
      productID: productID,
      accessToken: accessToken,
    );

    if (!result.success) return false;

    _transfer!.items.removeAt(index);

    notifyListeners();

    return true;
  }

  int getQuantitySent(int productID) {
    if (_transfer == null) return 0;

    final index = _transfer!.items.indexWhere(
      (item) => item.productID == productID,
    );

    if (index != -1) {
      return _transfer!.items[index].quantitySent!;
    }

    return 0;
  }

  int getQuantityReceived(int productID) {
    if (_transfer == null) return 0;

    final index = _transfer!.items.indexWhere(
      (item) => item.productID == productID,
    );

    if (index != -1) {
      return _transfer!.items[index].quantityReceived!;
    }

    return 0;
  }

  int getTotalQuantitySent() {
    if (_transfer == null) return 0;

    int total = 0;
    final length = _transfer!.items.length;

    for (int i = 0; i < length; i++) {
      total += _transfer!.items[i].quantitySent!;
    }

    return total;
  }

  int getTotalQuantityReceived() {
    if (_transfer == null) return 0;

    int total = 0;
    final length = _transfer!.items.length;

    for (int i = 0; i < length; i++) {
      total += _transfer!.items[i].quantityReceived!;
    }

    return total;
  }

  void clearReceivedItem(int productID) {
    if (_transfer == null) return;

    final index = _transfer!.items.indexWhere(
      (item) => item.productID == productID,
    );

    if (index != -1) {
      _transfer!.items[index].quantityReceived = 0;
    }

    notifyListeners();
  }

  void clear() {
    _transfer = null;
    notifyListeners();
  }
}
