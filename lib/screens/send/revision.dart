import 'package:boleto_digital/models/branch_model.dart';
import 'package:boleto_digital/models/dt_model.dart';
import 'package:boleto_digital/services/auth_service.dart';
import 'package:boleto_digital/services/client_storage.dart';
import 'package:boleto_digital/services/printer/print_bf.dart';
import 'package:boleto_digital/services/routes/dt_service.dart';
import 'package:boleto_digital/theme/app_colors.dart';
import 'package:boleto_digital/widgets/app_primary_button.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:provider/provider.dart';

class RevisionScreen extends StatefulWidget {
  const RevisionScreen({super.key});

  @override
  _RevisionScreenState createState() => _RevisionScreenState();
}

class _RevisionScreenState extends State<RevisionScreen> {
  final _storage = ClientStorage();
  String? printerMacAddress;

  bool _isLoading = false;
  bool _confirmEnabled = false;

  @override
  void initState() {
    // TODO: implement initState
    super.initState();

    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        setState(() => _confirmEnabled = true);
      }
    });
  }

  Future<bool> requestBluetooth() async {
    if (await Permission.bluetoothConnect.request().isGranted &&
        await Permission.bluetoothScan.request().isGranted) {
      return true;
    }

    return false;
  }

  Future<void> printTicket() async {
    final transfer = context.read<TransferProvider>().transfer;
    if (transfer == null || transfer.id == null || transfer.uuid == null) {
      throw StateError(
        'A movimentação foi criada sem um identificador válido. O comprovante não pode ser impresso.',
      );
    }

    bool bluetoothOn = await requestBluetooth();

    if (!bluetoothOn) return;

    List<BluetoothInfo> devices = await PrintBluetoothThermal.pairedBluetooths;

    if (devices.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Nenhuma impressora encontrada!")));

      return;
    }

    printerMacAddress = devices.first.macAdress;

    bool connected = await PrintBluetoothThermal.connect(
      macPrinterAddress: printerMacAddress!,
    );

    if (!connected) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          connected
              ? "Impressora conectada, iniciando impressão!"
              : "Falha ao conectar!, Tente novamente.",
        ),
      ),
    );

    final provider = transfer;

    final filiais = context.watch<BranchProvider>().branches;

    String? lojaOrigemNome = filiais
        .firstWhere(
          (branch) => branch.pdv == provider.lojaOrigem,
          orElse: () => Branch(
            pdv: -1,
            name: "Desconhecida",
            address: "",
            city: "",
            state: "",
            cnpj: "",
          ),
        )
        .name;

    String? lojaDestinoNome = filiais
        .firstWhere(
          (branch) => branch.pdv == provider.lojaDestino,
          orElse: () => Branch(
            pdv: -1,
            name: "Desconhecida",
            address: "",
            city: "",
            state: "",
            cnpj: "",
          ),
        )
        .name;

    // Inicia a impressão da etiqueta do Boleto Digital
    if (provider.tipoTransferencia!.toLowerCase() != "venda") {
      await imprimirBoleto(
        transferID: provider.id,
        transferType: provider.tipoTransferencia,
        transferUUID: provider.uuid,
        lojaOrigem: provider.lojaOrigem,
        lojaOrigemNome: lojaOrigemNome,
        lojaDestino: provider.lojaDestino,
        lojaDestinoNome: lojaDestinoNome,
        itens: provider.items,
        observacoes: provider.comments
      );
    }
  }

  Future<void> createMovimentacao() async {
    if (!mounted) return;

    try {
      bool hasAT = await _storage.isAccessTokenValid();

      if (!hasAT) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Tempo de sessão excedido, faça login novamente!"),
          ),
        );

        await AuthService().logout();
        if (mounted) Navigator.pushReplacementNamed(context, '/login');
        return;
      }

      final accessToken = await _storage.getAccessToken();
      final provider = context.read<TransferProvider>();

      final transfer = provider.transfer;
      
      if (transfer == null || transfer.id == null || transfer.uuid == null) {
        throw StateError(
          'Não foi possível identificar a movimentação. Volte e tente iniciar novamente.',
        );
      }

      final result = await DigitalTransferService().createMovimentacao(
        accessToken: accessToken!,
        digitalTransfer: transfer,
      );

      if (!result.success) {
        throw StateError(result.message);
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(result.message)));

      await printTicket();

      provider.clear();

      Navigator.pushNamed(context, '/home');
    } catch (e, stackTrace) {
      print("$e --- $stackTrace");
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("$e!")));

      context.read<TransferProvider>().clear();
      if (mounted) Navigator.pushNamed(context, '/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewHeight = MediaQuery.of(context).size.height;
    final viewWidth = MediaQuery.of(context).size.width;

    final transferProvider = context.read<TransferProvider>();

    final transfer = transferProvider.transfer;
    final itens = transfer?.items ?? [];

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
            Text('Passo 03 de 03', style: TextStyle(fontSize: 14)),
            Text('Revisão'),
          ],
        ),
        actions: [
          Row(
            spacing: 3,
            children: [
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
              Container(
                decoration: BoxDecoration(
                  color: AppColors.verdeBoti,
                  borderRadius: BorderRadius.circular(8),
                ),
                width: 30,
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
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: SizedBox(height: 20)),
                SliverToBoxAdapter(
                  child: Container(
                    margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    padding: EdgeInsets.all(20),
                    width: viewWidth * 0.9,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.roxoEudora.withAlpha(90),
                          blurRadius: 4,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 20,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 8,
                              children: [
                                Text(
                                  "ID DO BOLETO",
                                  style: TextStyle(
                                    color: const Color.fromARGB(
                                      255,
                                      94,
                                      94,
                                      94,
                                    ),
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  "VC-${transfer?.id}",
                                  style: TextStyle(
                                    color: AppColors.verdeBoti,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            Icon(
                              Icons.inventory_2_outlined,
                              color: const Color.fromARGB(100, 94, 94, 94),
                              size: 60,
                            ),
                          ],
                        ),
                        Divider(color: Colors.grey.withAlpha(50)),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 8,
                              children: [
                                Text(
                                  "ORIGEM",
                                  style: TextStyle(
                                    color: const Color.fromARGB(
                                      255,
                                      94,
                                      94,
                                      94,
                                    ),
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  "${transfer?.lojaOrigem == 1 ? "Escritório" : transfer?.lojaOrigem}",
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            Icon(
                              Icons.arrow_right_outlined,
                              color: AppColors.verdeBoti,
                              size: 32,
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 8,
                              children: [
                                Text(
                                  "DESTINO",
                                  style: TextStyle(
                                    color: const Color.fromARGB(
                                      255,
                                      94,
                                      94,
                                      94,
                                    ),
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  "${transfer?.lojaDestino == 1 ? "Escritório" : transfer?.lojaDestino}",
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(child: SizedBox(height: 20)),
                SliverToBoxAdapter(
                  child: SizedBox(
                    width: viewWidth * 0.9,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Container(
                          padding: EdgeInsets.all(12),
                          width: viewWidth * 0.4,
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.roxoEudora.withAlpha(90),
                                blurRadius: 4,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            spacing: 12,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Text(
                                "MOVIMENTAÇÃO",
                                style: TextStyle(
                                  color: const Color.fromARGB(255, 94, 94, 94),
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                "${transfer?.tipoTransferencia}",
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: EdgeInsets.all(12),
                          width: viewWidth * 0.4,
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.roxoEudora.withAlpha(90),
                                blurRadius: 4,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            spacing: 12,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Text(
                                "TOTAL DE ITENS",
                                style: TextStyle(
                                  color: const Color.fromARGB(255, 94, 94, 94),
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                "${transferProvider.getTotalQuantitySent()} Itens",
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(child: SizedBox(height: 20)),
                SliverToBoxAdapter(
                  child: SizedBox(
                    width: viewWidth * 0.8,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Text(
                          "ITENS DETALHADOS",
                          style: TextStyle(
                            color: const Color.fromARGB(255, 94, 94, 94),
                            fontSize: 14,
                          ),
                        ),
                        SizedBox(),
                        Text(
                          "${itens.length} SKUs",
                          style: TextStyle(
                            color: const Color.fromARGB(255, 94, 94, 94),
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(child: SizedBox(height: 10)),
                SliverList(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final item = itens[index];

                    return Container(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.verdeBoti,
                            blurRadius: 4,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Material(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                        child: ListTile(
                          leading: Text(
                            '${item.productID}',
                            style: TextStyle(fontSize: 16),
                          ),
                          title: Text(
                            '${item.description}',
                            maxLines: 1,
                            style: TextStyle(fontSize: 18),
                          ),
                          trailing: Text(
                            '${item.quantitySent}x',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    );
                  }, childCount: itens.length),
                ),
                SliverToBoxAdapter(child: SizedBox(height: 30)),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        height: viewHeight * 0.09,
        padding: EdgeInsets.all(2),
        decoration: BoxDecoration(color: Colors.transparent),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppPrimaryButton(
              label: 'CONFIRMAR',
              onPressed: (!_confirmEnabled || _isLoading)
                  ? null
                  : () async {
                      setState(() {
                        _isLoading = true;
                      });

                      try {
                        await createMovimentacao();
                      } finally {
                        if (mounted) {
                          setState(() {
                            _isLoading = false;
                          });
                        }
                      }
                    },
              icon: _isLoading ? null : Icons.arrow_right_outlined,
              backgroundColor: AppColors.verdeBoti,
              minimumSize: Size(viewWidth * 0.8, 40),
              child: _isLoading
                  ? CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.roxoEudora,
                    )
                  : Row(
                      children: [
                        Text(
                          "CONFIRMAR",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Icon(
                          Icons.arrow_right_outlined,
                          color: Colors.white,
                          size: 20,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
