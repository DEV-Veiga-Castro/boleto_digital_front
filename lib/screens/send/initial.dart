import 'dart:io';
import 'dart:math';

import 'package:boleto_digital/models/branch_model.dart';
import 'package:boleto_digital/models/dt_model.dart';
import 'package:boleto_digital/models/user_model.dart';
import 'package:boleto_digital/screens/home_screen.dart';
import 'package:boleto_digital/services/auth_service.dart';
import 'package:boleto_digital/services/client_storage.dart';
import 'package:boleto_digital/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';

class InitialSendScreen extends StatefulWidget {
  const InitialSendScreen({super.key});

  @override
  _InitialSendScreen createState() => _InitialSendScreen();
}

class _InitialSendScreen extends State<InitialSendScreen> {
  final _storage = ClientStorage();
  User? _user;
  // var values = products.map((product) => product['price'] as double)

  IconData iconTipoMov = Icons.keyboard_arrow_down;

  IconData iconLoja = Icons.store;

  IconData iconUserLock = Icons.lock;

  String selectedMovimentacao = "";

  dynamic selectedLojaDestino = "Selecionar unidade";

  String selectedUsuario = '';

  TextEditingController observacoesText = TextEditingController();

  File? file;
  bool selectedFile = false;
  num? fileSize;

  // Essa função executa tudo que estiver dentro dela antes mesmo da tela carregar
  @override
  void initState() {
    super.initState();
    preLoad();
    // loadBranches();
  }

  late TransferProvider _transferProvider;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    _transferProvider = context.read<TransferProvider>();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _transferProvider.clear();
    });
    super.dispose();
  }

  Future<void> preLoad() async {
    User? userProfile = await _storage.getUserProfile();

    if (!mounted) return;

    final transferProvider = context.read<TransferProvider>();

    if (transferProvider.transfer != null) {
      setState(() {
        selectedMovimentacao =
            transferProvider.transfer?.tipoTransferencia ?? "";
        selectedLojaDestino = transferProvider.transfer?.lojaDestino ?? "";
        observacoesText.text = transferProvider.transfer?.comments ?? "";
      });
    } else {
      selectedMovimentacao = "REGULAR";
    }

    setState(() {
      _user = userProfile;
    });
  }

  Future<void> loadFile() async {
    try {
      PlatformFile? result = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg', 'diff', 'jif'],
        compressionQuality: 2,
      );

      if (result == null) return;

      if (result.path == null) {
        throw Exception("Não foi possível acessar o camiho do arquivo.");
      }

      final selected = File(result.path!);

      fileSize = await selected.length();

      setState(() {
        file = selected;
        selectedFile = true;
        fileSize = fileSize! * pow(10, -6);
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao selecionar arquivo: $e'),
          backgroundColor: AppColors.vermelhoOui,
        ),
      );
    }
  }

  Future<void> saveTransferCache() async {
    try {
      User? userProfile = _storage.user;
      String? accessToken = await _storage.getAccessToken();
      final actualBranch = context.read<UserProvider>().user?.actualBranch;

      // Verifica se o token do usuário está válido, caso esteja, tenta o refresh do token, caso não esteja, redireciona para a tela de login.
      final isTokenValid = await _storage.isAccessTokenValid();

      if (!isTokenValid) {
        final isRefreshSuccessful = await AuthService().refreshToken();

        if (!isRefreshSuccessful) {
          // Redireciona para a tela de login
          Navigator.pushReplacementNamed(context, '/login');
          return;
        }
      }

      if (userProfile != null) {
        _user = _storage.user;
      }

      if (!mounted) return;

      if (selectedLojaDestino.toString() == "Selecionar unidade") {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Por favor, selecione uma unidade!"),
            backgroundColor: Colors.amber[200],
          ),
        );

        return;
      }

      // if (selectedMovimentacao == "VENDA" && observacoesText.text.isEmpty) {

      // }

      if (selectedMovimentacao == "BAIXA" && observacoesText.text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Por favor, informe o motivo da BAIXA, em OBSERVAÇÕES!",
            ),
            backgroundColor: Colors.amber[200],
          ),
        );

        return;
      }

      if (observacoesText.text == "FURTO / ROUBO" && file?.path == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Por favor, anexe o arquivo do B.O!", style: TextStyle(color: Colors.black),),
            backgroundColor: Colors.amber[200],
          ),
        );

        return;
      }

      DigitalTransfer? transfer;

      if (observacoesText.text == "FURTO / ROUBO" && file?.path != null) {
        transfer = DigitalTransfer(
          lojaOrigem: actualBranch,
          lojaDestino: selectedLojaDestino,
          tipoTransferencia: selectedMovimentacao,
          status: 'em_andamento',
          sendedBy: _user?.id,
          comments: observacoesText.text,
          items: [],
          file: file,
        );
      } else {
        transfer = DigitalTransfer(
          lojaOrigem: actualBranch,
          lojaDestino: selectedLojaDestino,
          tipoTransferencia: selectedMovimentacao,
          status: 'em_andamento',
          sendedBy: _user?.id,
          comments: observacoesText.text,
          items: [],
        );
      }

      final provider = context.read<TransferProvider>();
      final user = context.read<UserProvider>().user;

      await provider.setTransfer(transfer, accessToken!, user!.actualBranch!);

      // Provider.of(context, listen: false);
      // final provider = context.read<TransferProvider>();

      if (provider.transfer != null) {
        Navigator.pushNamed(context, "/send/insert");
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Ocorreu um erro ao salvar a movimentação, tente novamente!",
            ),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Erro ao salvar a movimentação, tente novamente! - $e",
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: AppColors.vermelhoOui,
        ),
      );
    }

    if (mounted) setState(() {});
  }

  Widget seletorMotivoBaixa() {
    if (selectedMovimentacao != "BAIXA") {
      return Container(
        padding: EdgeInsets.all(20),
        width: MediaQuery.of(context).size.width * 0.9,
        // height: viewHeight * 0.2,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.secondary,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withAlpha(150),
              blurRadius: 4,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "OBSERVAÇÕES",
              style: TextStyle(
                color: const Color.fromARGB(255, 94, 94, 94),
                fontSize: 12,
              ),
            ),
            TextField(
              controller: observacoesText,
              maxLines: 5,
              // expands: true,
              decoration: InputDecoration(
                hint: Text(
                  "Adicione detalhes importantes sobre esta movimentação...",
                  style: TextStyle(
                    color: const Color.fromARGB(150, 94, 94, 94).withAlpha(150),
                  ),
                ),
                border: InputBorder.none,
              ),
            ),
          ],
        ),
      );
    } else {
      return Container(
        padding: EdgeInsets.all(20),
        width: MediaQuery.of(context).size.width * 0.9,
        // height: viewHeight * 0.2,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.secondary,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withAlpha(150),
              blurRadius: 4,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              spacing: 12,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "MOTIVO DA BAIXA",
                  style: TextStyle(
                    fontSize: 12,
                    color: const Color.fromARGB(255, 94, 94, 94),
                  ),
                ),
                Text(observacoesText.text, style: TextStyle(fontSize: 18)),
              ],
            ),
            MenuAnchor(
              alignmentOffset: Offset(
                -(MediaQuery.of(context).size.width * 0.6),
                10,
              ),
              style: MenuStyle(
                // backgroundColor: WidgetStatePropertyAll(
                //   Theme.of(context).colorScheme.tertiary,
                // ),
                elevation: WidgetStatePropertyAll(2),
                shadowColor: WidgetStatePropertyAll(Colors.white),
              ),
              builder: (context, controller, child) {
                return ElevatedButton(
                  onFocusChange: (value) {
                    if (value) {
                      setState(() {
                        iconTipoMov = Icons.keyboard_arrow_up;
                      });
                    } else {
                      setState(() {
                        iconTipoMov = Icons.keyboard_arrow_down;
                      });
                    }
                  },
                  onPressed: () {
                    if (controller.isOpen) {
                      controller.close();
                      setState(() {
                        iconTipoMov = Icons.keyboard_arrow_down;
                      });
                    } else {
                      controller.open();
                      setState(() {
                        iconTipoMov = Icons.keyboard_arrow_up;
                      });
                    }
                  },
                  style: ButtonStyle(
                    backgroundColor: WidgetStatePropertyAll(Colors.transparent),
                    shadowColor: WidgetStatePropertyAll(Colors.transparent),
                  ),
                  child: Icon(
                    iconTipoMov,
                    size: 30,
                    color: AppColors.verdeBoti,
                  ),
                );
              },
              menuChildren: [
                MenuItemButton(
                  onPressed: () {
                    setState(() {
                      observacoesText.text = "AVARIA";
                      iconTipoMov = Icons.keyboard_arrow_down;
                    });
                  },
                  style: OutlinedButton.styleFrom(
                    minimumSize: Size(
                      MediaQuery.of(context).size.width * 0.8,
                      40,
                    ),
                  ),
                  child: const Text("AVARIA", style: TextStyle(fontSize: 14)),
                ),
                MenuItemButton(
                  onPressed: () {
                    setState(() {
                      observacoesText.text = "BRINDE";
                      iconTipoMov = Icons.keyboard_arrow_down;
                    });
                  },
                  style: OutlinedButton.styleFrom(
                    minimumSize: Size(
                      MediaQuery.of(context).size.width * 0.8,
                      40,
                    ),
                  ),
                  child: const Text("BRINDE", style: TextStyle(fontSize: 14)),
                ),
                MenuItemButton(
                  onPressed: () {
                    setState(() {
                      observacoesText.text = "DEMONSTRADOR";
                      iconTipoMov = Icons.keyboard_arrow_down;
                    });
                  },
                  style: OutlinedButton.styleFrom(
                    minimumSize: Size(
                      MediaQuery.of(context).size.width * 0.8,
                      40,
                    ),
                  ),
                  child: const Text(
                    "DEMONSTRADOR",
                    style: TextStyle(fontSize: 14),
                  ),
                ),
                MenuItemButton(
                  onPressed: () {
                    setState(() {
                      observacoesText.text = "FLACONETE / AMOSTRA";
                      iconTipoMov = Icons.keyboard_arrow_down;
                    });
                  },
                  style: OutlinedButton.styleFrom(
                    minimumSize: Size(
                      MediaQuery.of(context).size.width * 0.8,
                      40,
                    ),
                  ),
                  child: const Text(
                    "FLACONETE / AMOSTRA",
                    style: TextStyle(fontSize: 14),
                  ),
                ),
                MenuItemButton(
                  onPressed: () {
                    setState(() {
                      observacoesText.text = "FURTO / ROUBO";
                      iconTipoMov = Icons.keyboard_arrow_down;
                    });
                  },
                  style: OutlinedButton.styleFrom(
                    minimumSize: Size(
                      MediaQuery.of(context).size.width * 0.8,
                      40,
                    ),
                  ),
                  child: const Text(
                    "FURTO / ROUBO",
                    style: TextStyle(fontSize: 14),
                  ),
                ),
                MenuItemButton(
                  onPressed: () {
                    setState(() {
                      observacoesText.text = "VENCIMENTO";
                      iconTipoMov = Icons.keyboard_arrow_down;
                    });
                  },
                  style: OutlinedButton.styleFrom(
                    minimumSize: Size(
                      MediaQuery.of(context).size.width * 0.8,
                      40,
                    ),
                  ),
                  child: const Text(
                    "VENCIMENTO",
                    style: TextStyle(fontSize: 14),
                  ),
                ),
                MenuItemButton(
                  onPressed: () {
                    setState(() {
                      observacoesText.text = "QUEBRA ACIDENTAL";
                      iconTipoMov = Icons.keyboard_arrow_down;
                    });
                  },
                  style: OutlinedButton.styleFrom(
                    minimumSize: Size(
                      MediaQuery.of(context).size.width * 0.8,
                      40,
                    ),
                  ),
                  child: const Text(
                    "QUEBRA ACIDENTAL",
                    style: TextStyle(fontSize: 14),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewHeight = MediaQuery.of(context).size.height;
    final viewWidth = MediaQuery.of(context).size.width;

    final filiais = context.watch<BranchProvider>().branches;
    final userProvider = context.read<UserProvider>().user;

    return Scaffold(
      appBar: AppBar(
        elevation: 3,
        shadowColor: Colors.grey,
        toolbarHeight: viewHeight * 0.1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
        ),
        flexibleSpace: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.secondary,
            borderRadius: BorderRadius.only(
              bottomLeft: Radius.circular(20),
              bottomRight: Radius.circular(20),
            ),
          ),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Passo 01 de 03', style: TextStyle(fontSize: 14)),
            Text('Configuração Inicial'),
          ],
        ),
        actions: [
          Row(
            spacing: 3,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: AppColors.verdeBoti,
                  borderRadius: BorderRadius.circular(8),
                ),
                width: 30,
                height: 10,
              ),
              Container(
                decoration: BoxDecoration(
                  color: Colors.grey,
                  borderRadius: BorderRadius.circular(8),
                ),
                width: 20,
                height: 10,
              ),
              Container(
                decoration: BoxDecoration(
                  color: Colors.grey,
                  borderRadius: BorderRadius.circular(8),
                ),
                width: 20,
                height: 10,
              ),
              SizedBox(width: 10),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Center(
                child: Column(
                  spacing: 30,
                  // mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(height: 10),
                    Container(
                      width: viewWidth * 0.9,
                      // height: viewHeight * 0.1,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.secondary,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.grey.withAlpha(150),
                            blurRadius: 3,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            spacing: 12,
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "TIPO DE MOVIMENTAÇÃO",
                                style: TextStyle(
                                  fontSize: 12,
                                  color: const Color.fromARGB(255, 94, 94, 94),
                                ),
                              ),
                              Text(
                                selectedMovimentacao,
                                style: TextStyle(fontSize: 18),
                              ),
                            ],
                          ),
                          MenuAnchor(
                            alignmentOffset: Offset(-(viewWidth * 0.6), 10),
                            style: MenuStyle(
                              // backgroundColor: WidgetStatePropertyAll(
                              //   Theme.of(context).colorScheme.tertiary,
                              // ),
                              elevation: WidgetStatePropertyAll(2),
                              shadowColor: WidgetStatePropertyAll(Colors.white),
                            ),
                            builder: (context, controller, child) {
                              return ElevatedButton(
                                onFocusChange: (value) {
                                  if (value) {
                                    setState(() {
                                      iconTipoMov = Icons.keyboard_arrow_up;
                                    });
                                  } else {
                                    setState(() {
                                      iconTipoMov = Icons.keyboard_arrow_down;
                                    });
                                  }
                                },
                                onPressed: () {
                                  if (controller.isOpen) {
                                    controller.close();
                                    setState(() {
                                      iconTipoMov = Icons.keyboard_arrow_down;
                                    });
                                  } else {
                                    controller.open();
                                    setState(() {
                                      iconTipoMov = Icons.keyboard_arrow_up;
                                    });
                                  }
                                },
                                style: ButtonStyle(
                                  backgroundColor: WidgetStatePropertyAll(
                                    Colors.transparent,
                                  ),
                                  shadowColor: WidgetStatePropertyAll(
                                    Colors.transparent,
                                  ),
                                ),
                                child: Icon(
                                  iconTipoMov,
                                  size: 30,
                                  color: AppColors.verdeBoti,
                                ),
                              );
                            },
                            menuChildren: [
                              MenuItemButton(
                                onPressed: () {
                                  observacoesText.clear();
                                  setState(() {
                                    selectedMovimentacao = "REGULAR";
                                    iconTipoMov = Icons.keyboard_arrow_down;
                                  });
                                },
                                style: OutlinedButton.styleFrom(
                                  minimumSize: Size(viewWidth * 0.8, 40),
                                ),
                                child: const Text(
                                  "REGULAR",
                                  style: TextStyle(fontSize: 14),
                                ),
                              ),
                              MenuItemButton(
                                onPressed: () {
                                  observacoesText.clear();
                                  setState(() {
                                    selectedMovimentacao = "BAIXA";
                                    iconTipoMov = Icons.keyboard_arrow_down;
                                    selectedLojaDestino = filiais
                                        .where(
                                          (e) =>
                                              e.name!.startsWith("Esc") &&
                                              e.state ==
                                                  userProvider!.branch
                                                      .where(
                                                        (e) =>
                                                            e.pdv ==
                                                            userProvider
                                                                .actualBranch,
                                                      )
                                                      .first
                                                      .state,
                                        )
                                        .first
                                        .pdv;
                                  });
                                },
                                style: OutlinedButton.styleFrom(
                                  minimumSize: Size(viewWidth * 0.8, 40),
                                ),
                                child: const Text(
                                  "BAIXA",
                                  style: TextStyle(fontSize: 14),
                                ),
                              ),
                              MenuItemButton(
                                onPressed: () {
                                  observacoesText.clear();
                                  setState(() {
                                    selectedMovimentacao = "VENDA";
                                    iconTipoMov = Icons.keyboard_arrow_down;
                                  });
                                },
                                style: OutlinedButton.styleFrom(
                                  minimumSize: Size(viewWidth * 0.8, 40),
                                ),
                                child: const Text(
                                  "VENDA",
                                  style: TextStyle(fontSize: 14),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: EdgeInsets.all(20),
                      width: viewWidth * 0.9,
                      // height: viewHeight * 0.1,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.secondary,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            blurRadius: 4,
                            color: Colors.grey.withAlpha(150),
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 12,
                            children: [
                              Text(
                                "LOJA DE DESTINO",
                                style: TextStyle(
                                  fontSize: 12,
                                  color: const Color.fromARGB(255, 94, 94, 94),
                                ),
                              ),
                              SizedBox(
                                width: viewWidth * 0.59,
                                child: Text(
                                  "$selectedLojaDestino${selectedLojaDestino != "Selecionar unidade" ? " - ${filiais.where((e) => e.pdv == selectedLojaDestino).first.name}" : ""}",
                                  softWrap: false,
                                  style: TextStyle(
                                    fontSize: 18,
                                    overflow: TextOverflow.fade,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          MenuAnchor(
                            alignmentOffset: Offset(-(viewWidth * 0.6), 10),
                            style: MenuStyle(
                              // backgroundColor: WidgetStatePropertyAll(
                              //   Theme.of(context).colorScheme.tertiary,
                              // ),
                              elevation: WidgetStatePropertyAll(2),
                              shadowColor: WidgetStatePropertyAll(Colors.white),
                            ),
                            builder: (context, controller, child) {
                              return ElevatedButton(
                                onPressed: () {
                                  if (selectedMovimentacao == "BAIXA") {
                                    null;
                                  } else {
                                    if (controller.isOpen) {
                                      setState(() {
                                        controller.close();
                                        iconLoja = Icons.store;
                                      });
                                    } else {
                                      setState(() {
                                        controller.open();
                                        iconLoja = Icons.storefront;
                                      });
                                    }
                                  }
                                },
                                style: ButtonStyle(
                                  backgroundColor: WidgetStatePropertyAll(
                                    Colors.transparent,
                                  ),
                                  shadowColor: WidgetStatePropertyAll(
                                    Colors.transparent,
                                  ),
                                ),
                                child: Icon(
                                  iconLoja,
                                  size: 30,
                                  color: AppColors.verdeBoti,
                                ),
                              );
                            },
                            menuChildren: filiais
                                .where(
                                  (filial) =>
                                      filial.pdv !=
                                          userProvider!.actualBranch &&
                                      filial.state ==
                                          userProvider.branch
                                              .where(
                                                (e) =>
                                                    e.pdv ==
                                                    userProvider.actualBranch,
                                              )
                                              .first
                                              .state,
                                )
                                .map((filial) {
                                  return MenuItemButton(
                                    onPressed: () {
                                      setState(() {
                                        selectedLojaDestino = filial.pdv;
                                        iconLoja = Icons.store;
                                      });
                                    },
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: Size(viewWidth * 0.8, 40),
                                    ),
                                    child: Text(
                                      "${filial.pdv} | ${filial.name}",
                                      style: TextStyle(fontSize: 14),
                                    ),
                                  );
                                })
                                .toList(),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: EdgeInsets.all(20),
                      width: viewWidth * 0.9,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.secondary,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.grey.withAlpha(150),
                            blurRadius: 4,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Column(
                            spacing: 12,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "RESPONSÁVEL PELO ENVIO",
                                style: TextStyle(
                                  color: const Color.fromARGB(255, 94, 94, 94),
                                  fontSize: 12,
                                ),
                              ),
                              Text(
                                "${_user?.name?.capitalize()}",
                                style: TextStyle(fontSize: 18),
                              ),
                            ],
                          ),
                          // SizedBox(),
                          ElevatedButton(
                            onPressed: null,
                            style: ButtonStyle(
                              backgroundColor: WidgetStatePropertyAll(
                                Colors.transparent,
                              ),
                              shadowColor: WidgetStatePropertyAll(
                                Colors.transparent,
                              ),
                            ),
                            child: Icon(
                              iconUserLock,
                              size: 30,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    seletorMotivoBaixa(),
                    if (observacoesText.text == "FURTO / ROUBO")
                      Container(
                        padding: EdgeInsets.all(20),
                        width: MediaQuery.of(context).size.width * 0.9,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.secondary,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.grey.withAlpha(150),
                              blurRadius: 4,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          spacing: 12,
                          children: [
                            ElevatedButton(
                              onPressed: loadFile,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                foregroundColor: Theme.of(
                                  context,
                                ).colorScheme.onPrimary,
                              ),
                              child: Column(
                                spacing: 12,
                                children: [
                                  Icon(
                                    Icons.file_present_rounded,
                                    color: AppColors.verdeBoti,
                                    size: 38,
                                  ),
                                  Text(
                                    "Selecione o arquivo do B.O!",
                                    style: TextStyle(
                                      fontSize: 16,
                                      wordSpacing: 2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: 5),
                            Divider(thickness: 1, color: Colors.grey),
                            SizedBox(height: 5),
                            Container(
                              padding: EdgeInsets.all(20),
                              width: MediaQuery.of(context).size.width * 0.8,
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.secondary,
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.grey.withAlpha(150),
                                    blurRadius: 4,
                                    offset: Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SizedBox(
                                        width: viewWidth * 0.5,
                                        child: SingleChildScrollView(
                                          scrollDirection: Axis.horizontal,
                                          child: Text(
                                            selectedFile
                                                ? file!.uri.pathSegments.last
                                                : "Nenhum arquivo selecionado..",
                                          ),
                                        ),
                                      ),
                                      Text(
                                        selectedFile
                                            ? "${fileSize!.toStringAsFixed(2)} MB"
                                            : "",
                                      ),
                                    ],
                                  ),
                                  if (file?.path != null) IconButton(
                                    onPressed: () {
                                      setState(() {
                                        selectedFile = false;
                                        file = null;
                                        fileSize = null;
                                      });
                                    },
                                    icon: Icon(
                                      Icons.remove_circle_rounded,
                                      size: 26,
                                      color: Colors.redAccent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    SizedBox(
                      width: viewWidth * 0.8,
                      child: ElevatedButton(
                        onPressed: () async {
                          await saveTransferCache();
                        },
                        style: ButtonStyle(
                          backgroundColor: WidgetStatePropertyAll(
                            AppColors.verdeBoti,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              "CONTINUAR",
                              style: TextStyle(
                                fontSize: 18,
                                color: Colors.white,
                              ),
                            ),
                            Icon(
                              Icons.arrow_right,
                              size: 24,
                              color: Colors.white,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
