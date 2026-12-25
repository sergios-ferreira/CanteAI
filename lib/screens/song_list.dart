import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../scaled.dart';
import '../theme.dart';

/// Página com a lista de músicas, publicada na VPS (pasta site/canteai).
const songListUrl = 'https://api.riodotempo.com.br/canteai';

/// QR Code para o pessoal ver o repertório no celular.
class SongListScreen extends StatelessWidget {
  const SongListScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaled(
        child: Scaffold(
          body: Center(
            child: SingleChildScrollView(
              child: Center(
                child: Column(
                children: [
                  const Text('QR Code das músicas',
                      style: TextStyle(
                          fontFamily: displayFont, fontSize: 48, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  const Text('Aponte a câmera para o código e escolha a sua.',
                      style: TextStyle(fontSize: 24, color: AppColors.muted)),
                  const SizedBox(height: 32),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        color: Colors.white, borderRadius: BorderRadius.circular(20)),
                    child: QrImageView(data: songListUrl, size: 340),
                  ),
                  const SizedBox(height: 24),
                  const SelectableText(songListUrl,
                      style: TextStyle(fontSize: 24, color: AppColors.cyan)),
                ],
              ),
              ),
            ),
          ),
        ),
      );
}
