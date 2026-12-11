import 'dart:convert';

import 'package:boleto_digital/models/dt_model.dart';
import 'package:boleto_digital/services/auth_service.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

class UpdateResult {
  final bool success;
  final String message;
  UpdateResult(this.success, this.message);
}

class CreateTransferResult {
  final bool success;
  final String message;

  const CreateTransferResult({required this.success, required this.message});
}

class DigitalTransferService {
  var baseURL = const String.fromEnvironment('API_URL');

  Future<int> countMovimentacoes({
    required String accessToken,
    required String status,
  }) async {
    // Contagem de movimentações com status "PENDENTE/EM TRANSITO" ou "RECEBIDA"
    final url = Uri.parse('$baseURL/dt/in?status_transfer=$status');

    try {
      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        return data['count'] as int;
      } else if (response.statusCode == 401) {
        // Se o token for inválido ou expirado, desloga o usuário
        await AuthService().logout();
      }

      return 0;
    } catch (e) {
      print("Error fetching movimentacoes: $e");
      return 0;
    }
  }

  Future<CreateTransferResult> createMovimentacao({
    required String accessToken,
    required DigitalTransfer digitalTransfer,
  }) async {
    final url = Uri.parse('$baseURL/dt/');

    try {
      final request = http.MultipartRequest('POST', url);

      request.headers['Authorization'] = 'Bearer $accessToken';

      request.fields['digital_transfer_schema'] = jsonEncode(
        digitalTransfer.toJson(),
      );

      if (digitalTransfer.file != null) {
        request.files.add(
          http.MultipartFile.fromBytes(
            'file',
            await digitalTransfer.file!.readAsBytes(),
            filename: digitalTransfer.file!.uri.pathSegments.last,
          ),
        );
      }

      final response = await request.send();

      final responseBody = await response.stream.bytesToString();

      print('STATUS: ${response.statusCode}');
      print('BODY: $responseBody');

      // final response = await http.post(
      //   url,
      //   headers: {
      //     'Content-Type': 'application/json',
      //     'Authorization': 'Bearer $accessToken',
      //   },
      //   body: jsonEncode(payload),
      // );

      // print("STATUS: ${response.statusCode}");
      // print("DETAIL BODY: ${response.body}");

      final responseData = _decodeResponse(responseBody);
      if (response.statusCode == 201) {
        return CreateTransferResult(
          success: true,
          message:
              responseData['message']?.toString() ??
              'Movimentação criada com sucesso',
        );
      }

      return CreateTransferResult(
        success: false,
        message:
            responseData['detail']?.toString() ??
            responseData['message']?.toString() ??
            'Falha ao criar movimentação (HTTP ${response.statusCode})',
      );
    } catch (e) {
      return CreateTransferResult(
        success: false,
        message: 'Erro ao salvar movimentação: $e',
      );
    }
  }

  Map<String, dynamic> _decodeResponse(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  Future<UpdateResult> deleteMovimentacaoItem({
    required int transferID,
    required int productID,
    required String accessToken,
  }) async {
    final url = Uri.parse('$baseURL/dt/delete/item/$transferID/$productID');

    try {
      final response = await http.delete(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        return UpdateResult(true, data['message'] ?? "Atualizado com sucesso!");
      } else {
        final data = jsonDecode(response.body);

        return UpdateResult(
          true,
          data?['detail'] ??
              "Erro ao atualizar (status ${response.statusCode})",
        );
      }
    } catch (e) {
      print(e);
      return UpdateResult(false, "Ocorreu um erro ao atualizar os itens: $e");
    }
  }

  Future<Map<String, dynamic>> listLastMovimentacao({
    required String accessToken,
    required int branchID,
  }) async {
    final url = Uri.parse('$baseURL/dt/last/?branch_id=$branchID');

    try {
      // print(digitalTransfer.runtimeType);

      // print(digitalTransfer.toJson());

      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
      );

      print("STATUS: ${response.statusCode}");
      print("DETAIL BODY: ${response.body}");

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        Map<String, dynamic> responseData = {
          "transfer_id": data["transfer_id"],
          "transfer_uuid": data["transfer_uuid"],
        };

        return responseData;
      }
    } catch (e) {
      print("Erro ao salvar movimentação: $e");
      return {"transfer_id": -1};
    }

    return {"transfer_id": -1};
  }

  Future<UpdateResult> updateMovimentacaoItems({
    required String accessToken,
    required int transferID,
    required List<DigitalTransferItems> digitalItems,
    required String model,
  }) async {
    final url = Uri.parse("$baseURL/dt/$model/update/itens/$transferID");

    try {
      final body = jsonEncode({
        'items': digitalItems.map((e) => e.toJson()).toList(),
      });

      print(body);

      final response = await http.put(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: body,
      );

      print("STATUS: ${response.statusCode}");
      print("DETAIL BODY: ${response.body}");

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        return UpdateResult(true, data['message'] ?? "Atualizado com sucesso!");
      } else {
        final data = jsonDecode(response.body);

        return UpdateResult(
          true,
          data?['detail'] ??
              "Erro ao atualizar (status ${response.statusCode})",
        );
      }
    } catch (e) {
      print(e);
      return UpdateResult(false, "Ocorreu um erro ao atualizar os itens: $e");
    }
  }

  Future<List<DigitalTransfer>?> listMovimentacoesToReceive({
    required String accessToken,
    required int branchPDV,
    int? transferID,
    int? transferUUID,
    int limit = 50,
    int offset = 0,
  }) async {
    String filter = "&branch_id=$branchPDV";

    if (transferID != null) {
      filter = "$filter&transfer_id=$transferID";
    }

    if (transferUUID != null) {
      filter = "$filter&transfer_uuid=$transferUUID";
    }

    final url = Uri.parse(
      '$baseURL/dt/receive?limit=$limit&offset=$offset$filter',
    );

    try {
      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
      );

      print("STATUS CODE: ${response.statusCode}");
      print("BODY:: ${response.body}");

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        final history = (data as List)
            .map((item) => DigitalTransfer.fromJson(item))
            .toList();

        return history;
      }

      if (response.statusCode == 401) {
        await AuthService().logout();
      }

      return null;
    } catch (e) {
      print('Erro ao listar Movimentações: $e');

      return null;
    }
  }

  Future<String> updateTransferStatus({
    required String accessToken,
    required int transferID,
    required String status,
    required String model,
    bool? hasDiscrepancies,
  }) async {
    final url = Uri.parse('$baseURL/dt/$model/update/status/$transferID');

    try {
      final response = await http.patch(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode({
          "status": status,
          "has_discrepancies": hasDiscrepancies,
        }),
      );

      print("BODY:: ${response.body}");

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        return data['message'];
      } else {
        return data['detail'];
      }
    } catch (e) {
      return "Ocorreu um erro: {$e}";
    }
  }

  Future<List<dynamic>?> listFilteredMovimentacoes({
    required String accessToken,
    required int branchPDV,
    int? transferID,
    int? nfNumber,
    String? status,
    int? productCode,
    List<dynamic>? period,
  }) async {
    String searchUrl = "branch_pdv=$branchPDV";

    if (transferID != null) {
      searchUrl = "$searchUrl&id_transf=$transferID";
    }

    if (nfNumber != null) {
      searchUrl = "$searchUrl&nf_number=$nfNumber";
    }

    if (status != null) {
      searchUrl = "$searchUrl&status_transfer=$status";
    }

    if (productCode != null) {
      searchUrl = "$searchUrl&product_code=$productCode";
    }

    if (period != null) {
      String _inicio = DateFormat('yyyy-MM-dd').format(period[0]);
      String _final = DateFormat('yyyy-MM-dd').format(period[1]);

      searchUrl = "$searchUrl&transfer_period=$_inicio&transfer_period=$_final";
    }

    final url = Uri.parse('$baseURL/dt/self/search?$searchUrl');

    try {
      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
      );

      print("BODY:: ${response.body}");

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        final history = (data as List)
            .map((item) => DigitalTransfer.fromJson(item))
            .toList();

        history.reversed.toList();

        return history;
      } else {
        return (data as List);
      }
    } catch (e) {
      return ["Ocorreu um erro: $e"];
    }
  }
}
