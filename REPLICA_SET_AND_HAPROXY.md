# MongoDB Replica Set dengan HAProxy

## 1. **Pengantar MongoDB Replica Set**
MongoDB replica set adalah sekelompok server MongoDB yang bekerja bersama untuk menyediakan **redundansi data** dan **ketersediaan tinggi**. Replica set terdiri dari:

- **Primary Node**: Menangani semua operasi tulis dan mereplikasi data ke secondary nodes.
- **Secondary Nodes**: Mereplikasi data dari primary node dan dapat melayani operasi baca.
- **Arbiter (Opsional)**: Berpartisipasi dalam pemilihan primary tetapi tidak menyimpan data.

### **Cara Kerja**
1. **Operasi Tulis**: Semua operasi tulis diarahkan ke primary node.
2. **Operasi Baca**: Operasi baca dapat diarahkan ke primary atau secondary nodes.
3. **Failover**: Jika primary node gagal, replica set secara otomatis memilih primary baru.
4. **Konsistensi Data**: MongoDB memastikan konsistensi data menggunakan pengaturan Write Concern dan Read Concern.

---

## 2. **Integrasi dengan HAProxy**
HAProxy digunakan sebagai load balancer untuk mengelola koneksi ke MongoDB replica set. HAProxy mendistribusikan lalu lintas dan memastikan ketersediaan tinggi.

### **Konfigurasi HAProxy**
- **Frontend**: Menerima koneksi dari klien.
- **Backend**: Mendefinisikan node-node MongoDB (primary dan secondary).
- **Load Balancing**: Menggunakan metode round-robin untuk mendistribusikan koneksi.

### **Alur Kerja dengan HAProxy**
1. Klien terhubung ke HAProxy.
2. HAProxy meneruskan permintaan ke node-node MongoDB berdasarkan metode load balancing.
3. HAProxy dapat mendeteksi primary node menggunakan health check.

---

## 3. **Read/Write Separation**
Read/Write separation adalah teknik yang digunakan untuk mengoptimalkan performa database dengan cara mengarahkan:
- **Operasi Tulis**: Hanya ke primary node.
- **Operasi Baca**: Ke secondary nodes (atau kombinasi primary dan secondary).

### **Keuntungan**
- **Peningkatan Performa**: Mengurangi beban pada primary node dengan mengalihkan operasi baca ke secondary nodes.
- **Skalabilitas**: Memungkinkan sistem menangani lebih banyak permintaan baca dengan menambahkan secondary nodes.
- **Ketersediaan Tinggi**: Memastikan operasi baca tetap berjalan meskipun primary node gagal.

### **Implementasi dengan HAProxy (✅ SUDAH DITERAPKAN)**
Read/Write separation telah diimplementasikan dalam proyek ini dengan konfigurasi:

#### **Frontend Configuration:**
- **Write Frontend**: Port `27026` - Mengarahkan semua operasi tulis ke primary node
- **Read Frontend**: Port `27027` - Mendistribusikan operasi baca ke semua node (roundrobin)

#### **Backend Configuration:**
- **mongodb_write_backend**: Menggunakan `balance first` dengan backup nodes untuk failover
- **mongodb_read_backend**: Menggunakan `balance roundrobin` untuk distribusi beban baca

#### **Cara Penggunaan:**
```bash
# Operasi tulis (Write) - gunakan port 27026
mongosh --host localhost --port 27026 --username user --password pass

# Operasi baca (Read) - gunakan port 27027  
mongosh --host localhost --port 27027 --username user --password pass

# Akses eksternal
# Write: 100.97.154.70:27026
# Read:  100.97.154.70:27027
```

---

## 4. **Diagram**
```plaintext
+-------------------+       +-------------------+
|   Permintaan Klien| --->  |     HAProxy       |
+-------------------+       +-------------------+
                                   |
                                   v
                     +-------------------+   +-------------------+
                     |   Primary Node    |   | Secondary Node(s) |
                     +-------------------+   +-------------------+
                                   |
                                   v
                     +-------------------+
                     |     Oplog Sync    |
                     +-------------------+
```

---

## 5. **Poin Penting**
- MongoDB replica set menyediakan redundansi dan ketersediaan tinggi.
- HAProxy memastikan load balancing dan manajemen failover.
- Read/Write separation meningkatkan performa dan skalabilitas dengan mendistribusikan operasi secara tepat.

---

Untuk informasi lebih lanjut, lihat dokumentasi MongoDB dan HAProxy.