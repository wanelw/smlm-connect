-- SMLM CONNECT — Skema Database & RLS Policy (Supabase PostgreSQL)

-- 1. Buat / Perbarui Tabel participants (Data Peserta & Hasil Analisis)
CREATE TABLE IF NOT EXISTS public.participants (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  instance TEXT,
  role TEXT,
  answers JSONB,
  analysis JSONB,
  "createdAt" TIMESTAMPTZ DEFAULT NOW(),
  "deviceId" TEXT
);

-- Pastikan kolom yang dibutuhkan ada jika tabel sudah terbuat sebelumnya
ALTER TABLE public.participants ADD COLUMN IF NOT EXISTS instance TEXT;
ALTER TABLE public.participants ADD COLUMN IF NOT EXISTS role TEXT;
ALTER TABLE public.participants ADD COLUMN IF NOT EXISTS answers JSONB;
ALTER TABLE public.participants ADD COLUMN IF NOT EXISTS analysis JSONB;
ALTER TABLE public.participants ADD COLUMN IF NOT EXISTS "createdAt" TIMESTAMPTZ DEFAULT NOW();
ALTER TABLE public.participants ADD COLUMN IF NOT EXISTS "deviceId" TEXT;

-- 2. Buat / Perbarui Tabel commitments (Dinding Komitmen)
CREATE TABLE IF NOT EXISTS public.commitments (
  id TEXT PRIMARY KEY,
  text TEXT NOT NULL,
  author TEXT NOT NULL,
  instance TEXT,
  role TEXT,
  color TEXT,
  edited BOOLEAN DEFAULT FALSE,
  "createdAt" TIMESTAMPTZ DEFAULT NOW(),
  "deviceId" TEXT
);

ALTER TABLE public.commitments ADD COLUMN IF NOT EXISTS instance TEXT;
ALTER TABLE public.commitments ADD COLUMN IF NOT EXISTS role TEXT;
ALTER TABLE public.commitments ADD COLUMN IF NOT EXISTS color TEXT;
ALTER TABLE public.commitments ADD COLUMN IF NOT EXISTS edited BOOLEAN DEFAULT FALSE;
ALTER TABLE public.commitments ADD COLUMN IF NOT EXISTS "createdAt" TIMESTAMPTZ DEFAULT NOW();
ALTER TABLE public.commitments ADD COLUMN IF NOT EXISTS "deviceId" TEXT;

-- 3. Buat / Perbarui Tabel ratings (Rating Kepuasan)
CREATE TABLE IF NOT EXISTS public.ratings (
  id BIGSERIAL PRIMARY KEY,
  "deviceId" TEXT UNIQUE NOT NULL,
  rating INTEGER NOT NULL,
  "createdAt" TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.ratings ADD COLUMN IF NOT EXISTS "deviceId" TEXT;
ALTER TABLE public.ratings ADD COLUMN IF NOT EXISTS rating INTEGER;
ALTER TABLE public.ratings ADD COLUMN IF NOT EXISTS "createdAt" TIMESTAMPTZ DEFAULT NOW();

-- 4. Aktifkan Row Level Security (RLS)
ALTER TABLE public.participants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.commitments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ratings ENABLE ROW LEVEL SECURITY;

-- 5. Fungsi RPC Publik untuk Statistik Beranda (tanpa mengekspos data mentah peserta)
CREATE OR REPLACE FUNCTION public.get_public_stats()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  total_participants INTEGER;
  total_commitments INTEGER;
  avg_rating NUMERIC;
  avg_label TEXT;
BEGIN
  SELECT COUNT(*) INTO total_participants FROM public.participants;
  SELECT COUNT(*) INTO total_commitments FROM public.commitments;
  SELECT AVG(rating) INTO avg_rating FROM public.ratings;

  IF avg_rating IS NULL THEN
    avg_label := '-';
  ELSE
    avg_label := to_char(ROUND(avg_rating, 1), 'FM990.0') || '/5';
  END IF;

  RETURN jsonb_build_object(
    'totalParticipants', total_participants,
    'totalCommitments', total_commitments,
    'avgSatisfaction', avg_label
  );
END;
$$;

REVOKE ALL ON FUNCTION public.get_public_stats() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_public_stats() TO anon, authenticated;

-- 6. Kebijakan Akses RLS (Kerahasiaan Data Riset & Akses Peneliti)
-- Catatan: Buat akun peneliti di Supabase Dashboard -> Authentication -> Users
-- agar dapat login ke halaman /adminganteng.

-- Participants: publik (anon) hanya boleh mengirim jawaban tes (INSERT);
-- membaca & menghapus data peserta hanya untuk peneliti terautentikasi.
DROP POLICY IF EXISTS "Public participants policy" ON public.participants;
DROP POLICY IF EXISTS "Anon insert participants" ON public.participants;
DROP POLICY IF EXISTS "Admin full participants" ON public.participants;

CREATE POLICY "Anon insert participants" ON public.participants
  FOR INSERT TO anon WITH CHECK (true);

CREATE POLICY "Admin full participants" ON public.participants
  FOR ALL TO authenticated USING (true) WITH CHECK (true);

-- Commitments: publik boleh membaca, menambah, dan mengedit;
-- penghapusan hanya oleh peneliti terautentikasi.
DROP POLICY IF EXISTS "Public commitments policy" ON public.commitments;
DROP POLICY IF EXISTS "Public read commitments" ON public.commitments;
DROP POLICY IF EXISTS "Public insert commitments" ON public.commitments;
DROP POLICY IF EXISTS "Public update commitments" ON public.commitments;
DROP POLICY IF EXISTS "Admin delete commitments" ON public.commitments;

CREATE POLICY "Public read commitments" ON public.commitments
  FOR SELECT TO anon, authenticated USING (true);

CREATE POLICY "Public insert commitments" ON public.commitments
  FOR INSERT TO anon, authenticated WITH CHECK (true);

CREATE POLICY "Public update commitments" ON public.commitments
  FOR UPDATE TO anon, authenticated USING (true) WITH CHECK (true);

CREATE POLICY "Admin delete commitments" ON public.commitments
  FOR DELETE TO authenticated USING (true);

-- Ratings: publik boleh mengirim/memperbarui rating perangkat;
-- pembacaan & pengelolaan penuh oleh peneliti terautentikasi.
DROP POLICY IF EXISTS "Public ratings policy" ON public.ratings;
DROP POLICY IF EXISTS "Anon upsert ratings" ON public.ratings;
DROP POLICY IF EXISTS "Anon update ratings" ON public.ratings;
DROP POLICY IF EXISTS "Admin full ratings" ON public.ratings;

CREATE POLICY "Anon upsert ratings" ON public.ratings
  FOR INSERT TO anon WITH CHECK (true);

CREATE POLICY "Anon update ratings" ON public.ratings
  FOR UPDATE TO anon USING (true) WITH CHECK (true);

CREATE POLICY "Admin full ratings" ON public.ratings
  FOR ALL TO authenticated USING (true) WITH CHECK (true);
