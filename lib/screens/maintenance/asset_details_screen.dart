import 'package:flutter/material.dart';

import 'maintenance_create_screen.dart';
import '../../services/inventory_service.dart';

class AssetDetailsScreen extends StatelessWidget {
  final Map<String, dynamic> asset;

  const AssetDetailsScreen({super.key, required this.asset});

  @override
  Widget build(BuildContext context) {
    final name = asset['item_name']?.toString() ?? 'Registered Asset';

    return Scaffold(
      appBar: AppBar(title: const Text('Asset Details')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Center(
            child: Icon(Icons.verified, color: Colors.green, size: 64),
          ),
          const SizedBox(height: 12),
          const Center(
            child: Text(
              'Registered Asset Verified',
              style: TextStyle(
                color: Colors.green,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
          const SizedBox(height: 24),
          _detail('Asset Name', name),
          _detail('Barcode', asset['barcode']),
          _detail('Serial Number', asset['serial_number']),
          _detail('Condition', asset['condition']),
          _detail('Status', asset['status']),
          _detail('Location ID', asset['location_id']),
          _detail('Department ID', asset['department_id']),

          const SizedBox(height: 20),

          AssetPhotoGallery(assetId: int.parse(asset['id'].toString())),
          const SizedBox(height: 28),
          SizedBox(
            height: 50,
            child: FilledButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        MaintenanceCreateScreen(initialAsset: asset),
                  ),
                );
              },
              icon: const Icon(Icons.report_problem_outlined),
              label: const Text('Register Complaint'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _detail(String label, dynamic value) {
    return Card(
      child: ListTile(
        title: Text(label),
        subtitle: Text(
          value?.toString().isNotEmpty == true
              ? value.toString()
              : 'Not available',
        ),
      ),
    );
  }
}

class AssetPhotoGallery extends StatelessWidget {
  final int assetId;

  const AssetPhotoGallery({super.key, required this.assetId});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: InventoryService.getAssetPhotos(assetId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return const Text('Unable to load asset photographs.');
        }

        final photos = snapshot.data ?? [];

        if (photos.isEmpty) {
          return const Text(
            'No photographs have been added for this asset.',
            style: TextStyle(color: Colors.grey),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Asset Photographs',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 190,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: photos.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final photo = photos[index];

                  return ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(
                      photo['url'],
                      width: 230,
                      height: 190,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) {
                        return Container(
                          width: 230,
                          color: Colors.grey.shade200,
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.broken_image_outlined,
                            size: 40,
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
