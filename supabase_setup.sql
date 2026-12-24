-- ============================================================================
-- ERÇİN HAŞİMOĞLU SINIF PORTALI — SUPABASE SQL KURULUM DOSYASI
-- ============================================================================
-- Kullanım:
-- 1. Supabase panelinde sol menüden "SQL Editor" bölümünü açın.
-- 2. "New query" butonuna tıklayıp bu dosyanın TAMAMINI yapıştırın.
-- 3. "Run" butonuna basın.
--
-- Özellikler:
-- • Şifreler bcrypt (pgcrypto) ile özetlenerek saklanır (düz metin tutulmaz).
-- • Tüm tablolarda Row Level Security (RLS) açıktır; özel verilere doğrudan
--   anonim erişim kapalıdır. Tüm işlemler doğrulamalı RPC fonksiyonlarıyla yapılır.
-- • Tek yönetici hesabı otomatik oluşturulur: kullanıcı adı "ercin", şifre "123456".
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;

-- ----------------------------------------------------------------------------
-- 1. TABLOLAR
-- ----------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.portal_users (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  username TEXT NOT NULL UNIQUE,
  password_hash TEXT NOT NULL,
  role TEXT NOT NULL CHECK (role IN ('admin', 'student')),
  total_active_seconds INTEGER NOT NULL DEFAULT 0,
  last_seen_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.portal_sessions (
  token TEXT PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES public.portal_users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  expires_at TIMESTAMPTZ NOT NULL
);

CREATE TABLE IF NOT EXISTS public.portal_settings (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  mask_surnames BOOLEAN NOT NULL DEFAULT true,
  current_week INTEGER NOT NULL DEFAULT 1,
  picker_no_repeat BOOLEAN NOT NULL DEFAULT true,
  picker_only_hands BOOLEAN NOT NULL DEFAULT false,
  picker_picked_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
  picker_hand_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
  picker_last_picked_id TEXT NOT NULL DEFAULT '',
  picker_history JSONB NOT NULL DEFAULT '[]'::jsonb
);

CREATE TABLE IF NOT EXISTS public.tracked_students (
  id TEXT PRIMARY KEY,
  first_name TEXT NOT NULL,
  last_name TEXT NOT NULL DEFAULT '',
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.tracker_records (
  week INTEGER NOT NULL,
  student_id TEXT NOT NULL REFERENCES public.tracked_students(id) ON DELETE CASCADE,
  day_key TEXT NOT NULL CHECK (day_key IN ('pzt', 'sal', 'car', 'per', 'cum')),
  kind TEXT NOT NULL CHECK (kind IN ('attendance', 'homework')),
  status TEXT NOT NULL DEFAULT '',
  PRIMARY KEY (week, student_id, day_key, kind)
);

CREATE TABLE IF NOT EXISTS public.games (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  url TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.homeworks (
  id TEXT PRIMARY KEY,
  week INTEGER NOT NULL DEFAULT 1,
  subject TEXT NOT NULL DEFAULT 'Genel',
  title TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  due_date TEXT NOT NULL DEFAULT '',
  due_time TEXT NOT NULL DEFAULT '17:00',
  deadline_at TIMESTAMPTZ,
  file_name TEXT NOT NULL DEFAULT '',
  file_mime TEXT NOT NULL DEFAULT '',
  file_size INTEGER NOT NULL DEFAULT 0,
  file_data TEXT NOT NULL DEFAULT '',
  done BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.homework_submissions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  homework_id TEXT NOT NULL REFERENCES public.homeworks(id) ON DELETE CASCADE,
  student_id UUID NOT NULL REFERENCES public.portal_users(id) ON DELETE CASCADE,
  student_username TEXT NOT NULL,
  answer_text TEXT NOT NULL DEFAULT '',
  file_name TEXT NOT NULL DEFAULT '',
  file_mime TEXT NOT NULL DEFAULT '',
  file_size INTEGER NOT NULL DEFAULT 0,
  file_data TEXT NOT NULL DEFAULT '',
  grade TEXT NOT NULL DEFAULT '',
  teacher_feedback TEXT NOT NULL DEFAULT '',
  submitted_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  graded_at TIMESTAMPTZ,
  UNIQUE (homework_id, student_id)
);

CREATE TABLE IF NOT EXISTS public.lesson_plans (
  id TEXT PRIMARY KEY,
  week INTEGER NOT NULL DEFAULT 1,
  day_label TEXT NOT NULL DEFAULT '',
  title TEXT NOT NULL,
  content TEXT NOT NULL DEFAULT '',
  duration TEXT NOT NULL DEFAULT '',
  url TEXT NOT NULL DEFAULT '',
  file_name TEXT NOT NULL DEFAULT '',
  file_mime TEXT NOT NULL DEFAULT '',
  file_size INTEGER NOT NULL DEFAULT 0,
  file_data TEXT NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.resources (
  id TEXT PRIMARY KEY,
  type TEXT NOT NULL CHECK (type IN ('resource', 'note')),
  category TEXT NOT NULL DEFAULT 'Duyuru',
  title TEXT NOT NULL,
  body TEXT NOT NULL DEFAULT '',
  url TEXT NOT NULL DEFAULT '',
  pinned BOOLEAN NOT NULL DEFAULT false,
  date_label TEXT NOT NULL DEFAULT '',
  file_name TEXT NOT NULL DEFAULT '',
  file_mime TEXT NOT NULL DEFAULT '',
  file_size INTEGER NOT NULL DEFAULT 0,
  file_data TEXT NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.picker_students (
  id TEXT PRIMARY KEY,
  first_name TEXT NOT NULL,
  last_name TEXT NOT NULL DEFAULT '',
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  sender_id UUID NOT NULL REFERENCES public.portal_users(id) ON DELETE CASCADE,
  sender_username TEXT NOT NULL,
  recipient_id UUID NOT NULL REFERENCES public.portal_users(id) ON DELETE CASCADE,
  recipient_username TEXT NOT NULL,
  body TEXT NOT NULL DEFAULT '',
  file_name TEXT NOT NULL DEFAULT '',
  file_mime TEXT NOT NULL DEFAULT '',
  file_size INTEGER NOT NULL DEFAULT 0,
  file_data TEXT NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.activity_logs (
  id BIGSERIAL PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES public.portal_users(id) ON DELETE CASCADE,
  username TEXT NOT NULL,
  action_type TEXT NOT NULL,
  target_label TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_messages_sender ON public.messages(sender_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_messages_recipient ON public.messages(recipient_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_activity_user ON public.activity_logs(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_sessions_expires ON public.portal_sessions(expires_at);
CREATE INDEX IF NOT EXISTS idx_submissions_hw ON public.homework_submissions(homework_id);

-- ----------------------------------------------------------------------------
-- 2. ROW LEVEL SECURITY (TÜM DOĞRUDAN ERİŞİMİ KAPAT)
-- ----------------------------------------------------------------------------

ALTER TABLE public.portal_users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.portal_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.portal_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tracked_students ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tracker_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.games ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.homeworks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.homework_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.lesson_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.resources ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.picker_students ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.activity_logs ENABLE ROW LEVEL SECURITY;

-- Güvenlik gereği doğrudan tablo erişimini anon rolünden kaldırıyoruz.
-- Tüm veri alışverişi aşağıdaki doğrulamalı RPC fonksiyonlarıyla yapılır.
REVOKE ALL ON public.portal_users FROM anon, authenticated;
REVOKE ALL ON public.portal_sessions FROM anon, authenticated;
REVOKE ALL ON public.messages FROM anon, authenticated;
REVOKE ALL ON public.activity_logs FROM anon, authenticated;
REVOKE ALL ON public.homework_submissions FROM anon, authenticated;

-- ----------------------------------------------------------------------------
-- 3. VARSAYILAN VERİLER (YÖNETİCİ + ÖRNEK ÖĞRENCİLER)
-- ----------------------------------------------------------------------------

INSERT INTO public.portal_users (username, password_hash, role)
VALUES ('ercin', extensions.crypt('123456', extensions.gen_salt('bf')), 'admin')
ON CONFLICT (username) DO NOTHING;

INSERT INTO public.portal_settings (id, mask_surnames, current_week)
VALUES (1, true, 1)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.tracked_students (id, first_name, last_name, sort_order) VALUES
  ('st_1', 'Elif', 'Kaya', 1),
  ('st_2', 'Kerem', 'Yılmaz', 2),
  ('st_3', 'Zeynep', 'Aydın', 3),
  ('st_4', 'Emir', 'Şahin', 4),
  ('st_5', 'Defne', 'Demir', 5),
  ('st_6', 'Arda', 'Özkan', 6),
  ('st_7', 'Yağmur', 'Çelik', 7),
  ('st_8', 'Yusuf', 'Tan', 8),
  ('st_9', 'Ecrin', 'Mutlu', 9),
  ('st_10', 'Mert', 'Arslan', 10)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.picker_students (id, first_name, last_name, sort_order) VALUES
  ('st_1', 'Elif', 'Kaya', 1),
  ('st_2', 'Kerem', 'Yılmaz', 2),
  ('st_3', 'Zeynep', 'Aydın', 3),
  ('st_4', 'Emir', 'Şahin', 4),
  ('st_5', 'Defne', 'Demir', 5),
  ('st_6', 'Arda', 'Özkan', 6),
  ('st_7', 'Yağmur', 'Çelik', 7),
  ('st_8', 'Yusuf', 'Tan', 8),
  ('st_9', 'Ecrin', 'Mutlu', 9),
  ('st_10', 'Mert', 'Arslan', 10),
  ('pk_11', 'Azra', 'Kılıç', 11),
  ('pk_12', 'Ömer', 'Koç', 12),
  ('pk_13', 'Eylül', 'Bulut', 13),
  ('pk_14', 'Miraç', 'Güneş', 14),
  ('pk_15', 'Nehir', 'Kurt', 15),
  ('pk_16', 'Kaan', 'Polat', 16),
  ('pk_17', 'Asya', 'Aksoy', 17),
  ('pk_18', 'Çınar', 'Erdoğan', 18),
  ('pk_19', 'İpek', 'Korkmaz', 19),
  ('pk_20', 'Batu', 'Karaca', 20)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.homeworks (id, week, subject, title, description, due_date, due_time) VALUES
  ('hw_demo_1', 1, 'Türkçe', 'Okuma Parçası ve Özet Çalışması',
   'Bu hafta dağıtılan kısa hikâyeyi okuyup ana fikrini 5-6 cümleyle metin veya dosya olarak gönderiniz.',
   to_char(now() + interval '4 days', 'YYYY-MM-DD'), '17:00'),
  ('hw_demo_2', 1, 'Genel', 'Haftalık Kelime Defteri Güncellemesi',
   'Yeni öğrendiğiniz 10 sözcüğü anlamı ve örnek cümlesiyle kelime defterine yazıp paylaşınız.',
   to_char(now() + interval '7 days', 'YYYY-MM-DD'), '18:00')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.lesson_plans (id, week, day_label, title, content, duration) VALUES
  ('pl_demo_1', 1, 'Pazartesi - Çarşamba', 'Anlama ve İfade Becerileri',
   'Metin üzerinden ana fikir bulma, yardımcı düşünceleri ayırma ve sınıf içi sözlü değerlendirme etkinlikleri.',
   '4 Ders Saati')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.resources (id, type, category, title, body, pinned, date_label) VALUES
  ('res_demo_1', 'note', 'Duyuru', 'Sınıf Portalına Hoş Geldiniz',
   'Ödevlerinizi, ders planlarını, kaynakları ve eğitici oyunları buradan takip edebilirsiniz. Ödevlere cevap göndermek ve mesajlaşmak için öğrenci hesabınızla kayıt olup giriş yapın.',
   true, to_char(now(), 'YYYY-MM-DD'))
ON CONFLICT (id) DO NOTHING;

-- ----------------------------------------------------------------------------
-- 4. İÇ YARDIMCI FONKSİYONLAR
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public._normalize_username(p_username TEXT)
RETURNS TEXT
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT lower(btrim(coalesce(p_username, '')));
$$;

CREATE OR REPLACE FUNCTION public._require_session(p_token TEXT)
RETURNS public.portal_users
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_user public.portal_users;
BEGIN
  IF coalesce(btrim(p_token), '') = '' THEN
    RAISE EXCEPTION 'Oturum gerekli. Lütfen giriş yapın.';
  END IF;

  SELECT u.* INTO v_user
  FROM public.portal_sessions s
  JOIN public.portal_users u ON u.id = s.user_id
  WHERE s.token = p_token
    AND s.expires_at > now();

  IF v_user.id IS NULL THEN
    RAISE EXCEPTION 'Oturumunuz geçersiz veya süresi dolmuş. Lütfen tekrar giriş yapın.';
  END IF;

  RETURN v_user;
END;
$$;

CREATE OR REPLACE FUNCTION public._require_admin(p_token TEXT)
RETURNS public.portal_users
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_user public.portal_users;
BEGIN
  v_user := public._require_session(p_token);
  IF v_user.role <> 'admin' THEN
    RAISE EXCEPTION 'Bu işlem için yönetici yetkisi gereklidir.';
  END IF;
  RETURN v_user;
END;
$$;

-- Dosya boyutu güvenlik kontrolü (yaklaşık 2 MB ham dosya -> ~2.9 MB base64)
CREATE OR REPLACE FUNCTION public._validate_file(p_file_size INTEGER, p_file_data TEXT)
RETURNS VOID
LANGUAGE plpgsql
IMMUTABLE
AS $$
BEGIN
  IF coalesce(p_file_size, 0) > 2200000 OR length(coalesce(p_file_data, '')) > 3100000 THEN
    RAISE EXCEPTION 'Dosya boyutu çok büyük (maksimum 2 MB).';
  END IF;
END;
$$;

-- ----------------------------------------------------------------------------
-- 5. KİMLİK DOĞRULAMA RPC FONKSİYONLARI
-- ----------------------------------------------------------------------------

-- Öğrenci Kayıt (yalnızca kullanıcı adı ve parola)
CREATE OR REPLACE FUNCTION public.portal_register_student(p_username TEXT, p_password TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_user TEXT := public._normalize_username(p_username);
  v_id UUID;
BEGIN
  IF v_user !~ '^[a-z0-9_.-]{3,32}$' THEN
    RAISE EXCEPTION 'Kullanıcı adı 3-32 karakter olmalı; yalnızca küçük harf, rakam, nokta, alt tire veya tire içerebilir.';
  END IF;
  IF v_user = 'ercin' THEN
    RAISE EXCEPTION 'Bu kullanıcı adı kullanılamaz.';
  END IF;
  IF length(coalesce(p_password, '')) < 4 OR length(p_password) > 128 THEN
    RAISE EXCEPTION 'Parola en az 4 karakter olmalıdır.';
  END IF;
  IF EXISTS (SELECT 1 FROM public.portal_users WHERE username = v_user) THEN
    RAISE EXCEPTION 'Bu kullanıcı adı zaten kayıtlı. Lütfen giriş yapın.';
  END IF;

  INSERT INTO public.portal_users (username, password_hash, role)
  VALUES (v_user, extensions.crypt(p_password, extensions.gen_salt('bf')), 'student')
  RETURNING id INTO v_id;

  INSERT INTO public.activity_logs (user_id, username, action_type, target_label)
  VALUES (v_id, v_user, 'register', 'Sisteme kayıt oldu');

  RETURN jsonb_build_object('ok', true, 'username', v_user);
END;
$$;

-- Giriş (yönetici ve öğrenci)
CREATE OR REPLACE FUNCTION public.portal_login(p_username TEXT, p_password TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_uname TEXT := public._normalize_username(p_username);
  v_user public.portal_users;
  v_token TEXT;
BEGIN
  SELECT * INTO v_user
  FROM public.portal_users
  WHERE username = v_uname;

  IF v_user.id IS NULL OR v_user.password_hash <> extensions.crypt(coalesce(p_password, ''), v_user.password_hash) THEN
    RAISE EXCEPTION 'Kullanıcı adı veya parola hatalı.';
  END IF;

  DELETE FROM public.portal_sessions WHERE expires_at <= now();

  v_token := encode(extensions.gen_random_bytes(32), 'hex');
  INSERT INTO public.portal_sessions (token, user_id, expires_at)
  VALUES (v_token, v_user.id, now() + interval '7 days');

  UPDATE public.portal_users SET last_seen_at = now() WHERE id = v_user.id;

  IF v_user.role = 'student' THEN
    INSERT INTO public.activity_logs (user_id, username, action_type, target_label)
    VALUES (v_user.id, v_user.username, 'login', 'Sisteme giriş yaptı');
  END IF;

  RETURN jsonb_build_object(
    'token', v_token,
    'user', jsonb_build_object(
      'id', v_user.id,
      'username', v_user.username,
      'role', v_user.role,
      'total_active_seconds', v_user.total_active_seconds
    )
  );
END;
$$;

-- Oturum Doğrulama
CREATE OR REPLACE FUNCTION public.portal_me(p_token TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_user public.portal_users;
BEGIN
  v_user := public._require_session(p_token);
  RETURN jsonb_build_object(
    'id', v_user.id,
    'username', v_user.username,
    'role', v_user.role,
    'total_active_seconds', v_user.total_active_seconds
  );
END;
$$;

-- Çıkış
CREATE OR REPLACE FUNCTION public.portal_logout(p_token TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
BEGIN
  DELETE FROM public.portal_sessions WHERE token = p_token;
  RETURN jsonb_build_object('ok', true);
END;
$$;

-- ----------------------------------------------------------------------------
-- 6. GENEL PORTAL VERİSİ OKUMA (GİZLİ KULLANICI/MESAJ/LOG İÇERMEZ)
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.portal_get_public_data()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_settings public.portal_settings;
BEGIN
  SELECT * INTO v_settings FROM public.portal_settings WHERE id = 1;

  RETURN jsonb_build_object(
    'settings', jsonb_build_object(
      'maskSurnames', coalesce(v_settings.mask_surnames, true),
      'currentWeek', coalesce(v_settings.current_week, 1)
    ),
    'students', coalesce((
      SELECT jsonb_agg(jsonb_build_object(
        'id', id, 'firstName', first_name, 'lastName', last_name
      ) ORDER BY sort_order, created_at)
      FROM public.tracked_students
    ), '[]'::jsonb),
    'trackerRecords', coalesce((
      SELECT jsonb_agg(jsonb_build_object(
        'week', week, 'studentId', student_id, 'day', day_key, 'kind', kind, 'status', status
      ))
      FROM public.tracker_records
    ), '[]'::jsonb),
    'games', coalesce((
      SELECT jsonb_agg(jsonb_build_object(
        'id', id, 'name', name, 'url', url, 'desc', description
      ) ORDER BY created_at DESC)
      FROM public.games
    ), '[]'::jsonb),
    'homeworks', coalesce((
      SELECT jsonb_agg(jsonb_build_object(
        'id', id,
        'week', week,
        'subject', subject,
        'title', title,
        'description', description,
        'dueDate', due_date,
        'dueTime', due_time,
        'deadlineAt', deadline_at,
        'isExpired', (deadline_at IS NOT NULL AND now() > deadline_at),
        'fileName', file_name,
        'fileMime', file_mime,
        'fileSize', file_size,
        'fileData', file_data,
        'done', done
      ) ORDER BY created_at DESC)
      FROM public.homeworks
    ), '[]'::jsonb),
    'lessonPlans', coalesce((
      SELECT jsonb_agg(jsonb_build_object(
        'id', id,
        'week', week,
        'day', day_label,
        'title', title,
        'content', content,
        'duration', duration,
        'url', url,
        'fileName', file_name,
        'fileMime', file_mime,
        'fileSize', file_size,
        'fileData', file_data
      ) ORDER BY created_at DESC)
      FROM public.lesson_plans
    ), '[]'::jsonb),
    'resources', coalesce((
      SELECT jsonb_agg(jsonb_build_object(
        'id', id,
        'type', type,
        'category', category,
        'title', title,
        'body', body,
        'url', url,
        'pinned', pinned,
        'date', date_label,
        'fileName', file_name,
        'fileMime', file_mime,
        'fileSize', file_size,
        'fileData', file_data
      ) ORDER BY pinned DESC, created_at DESC)
      FROM public.resources
    ), '[]'::jsonb),
    'picker', jsonb_build_object(
      'noRepeat', coalesce(v_settings.picker_no_repeat, true),
      'onlyHands', coalesce(v_settings.picker_only_hands, false),
      'pickedIds', coalesce(v_settings.picker_picked_ids, '[]'::jsonb),
      'handIds', coalesce(v_settings.picker_hand_ids, '[]'::jsonb),
      'lastPickedId', coalesce(v_settings.picker_last_picked_id, ''),
      'history', coalesce(v_settings.picker_history, '[]'::jsonb),
      'students', coalesce((
        SELECT jsonb_agg(jsonb_build_object(
          'id', id, 'firstName', first_name, 'lastName', last_name
        ) ORDER BY sort_order, created_at)
        FROM public.picker_students
      ), '[]'::jsonb)
    )
  );
END;
$$;

-- ----------------------------------------------------------------------------
-- 7. YÖNETİCİ PORTAL DÜZENLEME FONKSİYONLARI
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.portal_save_setting(
  p_token TEXT,
  p_mask_surnames BOOLEAN,
  p_current_week INTEGER
)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
  PERFORM public._require_admin(p_token);
  UPDATE public.portal_settings
  SET mask_surnames = coalesce(p_mask_surnames, mask_surnames),
      current_week = GREATEST(1, coalesce(p_current_week, current_week))
  WHERE id = 1;
  RETURN jsonb_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.portal_add_game(
  p_token TEXT, p_id TEXT, p_name TEXT, p_url TEXT, p_desc TEXT
)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
  PERFORM public._require_admin(p_token);
  INSERT INTO public.games (id, name, url, description)
  VALUES (p_id, btrim(p_name), btrim(p_url), coalesce(p_desc, ''));
  RETURN jsonb_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.portal_delete_game(p_token TEXT, p_id TEXT)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
  PERFORM public._require_admin(p_token);
  DELETE FROM public.games WHERE id = p_id;
  RETURN jsonb_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.portal_add_tracked_student(
  p_token TEXT, p_id TEXT, p_first_name TEXT, p_last_name TEXT
)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE
  v_order INTEGER;
BEGIN
  PERFORM public._require_admin(p_token);
  SELECT coalesce(MAX(sort_order), 0) + 1 INTO v_order FROM public.tracked_students;
  INSERT INTO public.tracked_students (id, first_name, last_name, sort_order)
  VALUES (p_id, btrim(p_first_name), coalesce(btrim(p_last_name), ''), v_order);
  RETURN jsonb_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.portal_delete_tracked_student(p_token TEXT, p_id TEXT)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
  PERFORM public._require_admin(p_token);
  DELETE FROM public.tracked_students WHERE id = p_id;
  RETURN jsonb_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.portal_set_tracker_record(
  p_token TEXT, p_week INTEGER, p_student_id TEXT, p_day_key TEXT, p_kind TEXT, p_status TEXT
)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
  PERFORM public._require_admin(p_token);
  INSERT INTO public.tracker_records (week, student_id, day_key, kind, status)
  VALUES (p_week, p_student_id, p_day_key, p_kind, coalesce(p_status, ''))
  ON CONFLICT (week, student_id, day_key, kind)
  DO UPDATE SET status = EXCLUDED.status;
  RETURN jsonb_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.portal_add_homework(
  p_token TEXT,
  p_id TEXT,
  p_week INTEGER,
  p_subject TEXT,
  p_title TEXT,
  p_description TEXT,
  p_due_date TEXT,
  p_due_time TEXT,
  p_deadline_at TIMESTAMPTZ,
  p_file_name TEXT,
  p_file_mime TEXT,
  p_file_size INTEGER,
  p_file_data TEXT
)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
  PERFORM public._require_admin(p_token);
  PERFORM public._validate_file(p_file_size, p_file_data);
  INSERT INTO public.homeworks (
    id, week, subject, title, description, due_date, due_time, deadline_at,
    file_name, file_mime, file_size, file_data, done
  ) VALUES (
    p_id, coalesce(p_week, 1), coalesce(btrim(p_subject), 'Genel'), btrim(p_title),
    coalesce(p_description, ''), coalesce(p_due_date, ''), coalesce(p_due_time, '17:00'),
    p_deadline_at, coalesce(p_file_name, ''), coalesce(p_file_mime, ''),
    coalesce(p_file_size, 0), coalesce(p_file_data, ''), false
  );
  RETURN jsonb_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.portal_toggle_homework(p_token TEXT, p_id TEXT)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
  PERFORM public._require_admin(p_token);
  UPDATE public.homeworks SET done = NOT done WHERE id = p_id;
  RETURN jsonb_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.portal_delete_homework(p_token TEXT, p_id TEXT)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
  PERFORM public._require_admin(p_token);
  DELETE FROM public.homeworks WHERE id = p_id;
  RETURN jsonb_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.portal_add_lesson_plan(
  p_token TEXT,
  p_id TEXT,
  p_week INTEGER,
  p_day TEXT,
  p_title TEXT,
  p_content TEXT,
  p_duration TEXT,
  p_url TEXT,
  p_file_name TEXT,
  p_file_mime TEXT,
  p_file_size INTEGER,
  p_file_data TEXT
)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
  PERFORM public._require_admin(p_token);
  PERFORM public._validate_file(p_file_size, p_file_data);
  INSERT INTO public.lesson_plans (
    id, week, day_label, title, content, duration, url,
    file_name, file_mime, file_size, file_data
  ) VALUES (
    p_id, coalesce(p_week, 1), coalesce(p_day, ''), btrim(p_title),
    coalesce(p_content, ''), coalesce(p_duration, ''), coalesce(p_url, ''),
    coalesce(p_file_name, ''), coalesce(p_file_mime, ''),
    coalesce(p_file_size, 0), coalesce(p_file_data, '')
  );
  RETURN jsonb_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.portal_delete_lesson_plan(p_token TEXT, p_id TEXT)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
  PERFORM public._require_admin(p_token);
  DELETE FROM public.lesson_plans WHERE id = p_id;
  RETURN jsonb_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.portal_add_resource(
  p_token TEXT,
  p_id TEXT,
  p_type TEXT,
  p_category TEXT,
  p_title TEXT,
  p_body TEXT,
  p_url TEXT,
  p_pinned BOOLEAN,
  p_date TEXT,
  p_file_name TEXT,
  p_file_mime TEXT,
  p_file_size INTEGER,
  p_file_data TEXT
)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
  PERFORM public._require_admin(p_token);
  PERFORM public._validate_file(p_file_size, p_file_data);
  INSERT INTO public.resources (
    id, type, category, title, body, url, pinned, date_label,
    file_name, file_mime, file_size, file_data
  ) VALUES (
    p_id, p_type, coalesce(p_category, 'Duyuru'), btrim(p_title),
    coalesce(p_body, ''), coalesce(p_url, ''), coalesce(p_pinned, false),
    coalesce(p_date, ''), coalesce(p_file_name, ''), coalesce(p_file_mime, ''),
    coalesce(p_file_size, 0), coalesce(p_file_data, '')
  );
  RETURN jsonb_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.portal_delete_resource(p_token TEXT, p_id TEXT)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
  PERFORM public._require_admin(p_token);
  DELETE FROM public.resources WHERE id = p_id;
  RETURN jsonb_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.portal_add_picker_student(
  p_token TEXT, p_id TEXT, p_first_name TEXT, p_last_name TEXT
)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE
  v_order INTEGER;
BEGIN
  PERFORM public._require_admin(p_token);
  SELECT coalesce(MAX(sort_order), 0) + 1 INTO v_order FROM public.picker_students;
  INSERT INTO public.picker_students (id, first_name, last_name, sort_order)
  VALUES (p_id, btrim(p_first_name), coalesce(btrim(p_last_name), ''), v_order);
  RETURN jsonb_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.portal_delete_picker_student(p_token TEXT, p_id TEXT)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
  PERFORM public._require_admin(p_token);
  DELETE FROM public.picker_students WHERE id = p_id;
  RETURN jsonb_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.portal_save_picker_state(
  p_token TEXT,
  p_no_repeat BOOLEAN,
  p_only_hands BOOLEAN,
  p_picked_ids JSONB,
  p_hand_ids JSONB,
  p_last_picked_id TEXT,
  p_history JSONB
)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
  PERFORM public._require_admin(p_token);
  UPDATE public.portal_settings
  SET picker_no_repeat = coalesce(p_no_repeat, picker_no_repeat),
      picker_only_hands = coalesce(p_only_hands, picker_only_hands),
      picker_picked_ids = coalesce(p_picked_ids, '[]'::jsonb),
      picker_hand_ids = coalesce(p_hand_ids, '[]'::jsonb),
      picker_last_picked_id = coalesce(p_last_picked_id, ''),
      picker_history = coalesce(p_history, '[]'::jsonb)
  WHERE id = 1;
  RETURN jsonb_build_object('ok', true);
END;
$$;

-- ----------------------------------------------------------------------------
-- 8. ÖDEV TESLİMİ & DEĞERLENDİRME (NOTLANDIRMA)
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.portal_submit_homework(
  p_token TEXT,
  p_homework_id TEXT,
  p_answer_text TEXT,
  p_file_name TEXT,
  p_file_mime TEXT,
  p_file_size INTEGER,
  p_file_data TEXT
)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE
  v_user public.portal_users;
  v_hw public.homeworks;
BEGIN
  v_user := public._require_session(p_token);
  IF v_user.role <> 'student' THEN
    RAISE EXCEPTION 'Ödev teslimini yalnızca öğrenci hesapları yapabilir.';
  END IF;

  SELECT * INTO v_hw FROM public.homeworks WHERE id = p_homework_id;
  IF v_hw.id IS NULL THEN
    RAISE EXCEPTION 'Ödev bulunamadı.';
  END IF;
  IF v_hw.done THEN
    RAISE EXCEPTION 'Bu ödev öğretmen tarafından kapatılmış.';
  END IF;
  IF v_hw.deadline_at IS NOT NULL AND now() > v_hw.deadline_at THEN
    RAISE EXCEPTION 'Bu ödevin teslim süresi dolduğu için pasif durumdadır.';
  END IF;
  IF coalesce(btrim(p_answer_text), '') = '' AND coalesce(p_file_data, '') = '' THEN
    RAISE EXCEPTION 'Lütfen metin cevabı yazın veya dosya yükleyin.';
  END IF;
  PERFORM public._validate_file(p_file_size, p_file_data);

  INSERT INTO public.homework_submissions (
    homework_id, student_id, student_username, answer_text,
    file_name, file_mime, file_size, file_data, submitted_at
  ) VALUES (
    p_homework_id, v_user.id, v_user.username, coalesce(p_answer_text, ''),
    coalesce(p_file_name, ''), coalesce(p_file_mime, ''),
    coalesce(p_file_size, 0), coalesce(p_file_data, ''), now()
  )
  ON CONFLICT (homework_id, student_id) DO UPDATE SET
    answer_text = EXCLUDED.answer_text,
    file_name = CASE WHEN EXCLUDED.file_data <> '' THEN EXCLUDED.file_name ELSE homework_submissions.file_name END,
    file_mime = CASE WHEN EXCLUDED.file_data <> '' THEN EXCLUDED.file_mime ELSE homework_submissions.file_mime END,
    file_size = CASE WHEN EXCLUDED.file_data <> '' THEN EXCLUDED.file_size ELSE homework_submissions.file_size END,
    file_data = CASE WHEN EXCLUDED.file_data <> '' THEN EXCLUDED.file_data ELSE homework_submissions.file_data END,
    submitted_at = now();

  INSERT INTO public.activity_logs (user_id, username, action_type, target_label)
  VALUES (v_user.id, v_user.username, 'homework_submit', 'Ödev gönderdi: ' || v_hw.title);

  RETURN jsonb_build_object('ok', true);
END;
$$;

-- Öğretmen tüm teslimleri, öğrenci ise yalnızca kendi teslimini görür
CREATE OR REPLACE FUNCTION public.portal_get_submissions(p_token TEXT)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE
  v_user public.portal_users;
BEGIN
  v_user := public._require_session(p_token);
  IF v_user.role = 'admin' THEN
    RETURN coalesce((
      SELECT jsonb_agg(jsonb_build_object(
        'id', id,
        'homeworkId', homework_id,
        'studentUsername', student_username,
        'answerText', answer_text,
        'fileName', file_name,
        'fileMime', file_mime,
        'fileSize', file_size,
        'fileData', file_data,
        'grade', grade,
        'teacherFeedback', teacher_feedback,
        'submittedAt', submitted_at,
        'gradedAt', graded_at
      ) ORDER BY submitted_at DESC)
      FROM public.homework_submissions
    ), '[]'::jsonb);
  ELSE
    RETURN coalesce((
      SELECT jsonb_agg(jsonb_build_object(
        'id', id,
        'homeworkId', homework_id,
        'studentUsername', student_username,
        'answerText', answer_text,
        'fileName', file_name,
        'fileMime', file_mime,
        'fileSize', file_size,
        'fileData', file_data,
        'grade', grade,
        'teacherFeedback', teacher_feedback,
        'submittedAt', submitted_at,
        'gradedAt', graded_at
      ) ORDER BY submitted_at DESC)
      FROM public.homework_submissions
      WHERE student_id = v_user.id
    ), '[]'::jsonb);
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.portal_grade_submission(
  p_token TEXT, p_submission_id UUID, p_grade TEXT, p_feedback TEXT
)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
  PERFORM public._require_admin(p_token);
  UPDATE public.homework_submissions
  SET grade = coalesce(btrim(p_grade), ''),
      teacher_feedback = coalesce(btrim(p_feedback), ''),
      graded_at = now()
  WHERE id = p_submission_id;
  RETURN jsonb_build_object('ok', true);
END;
$$;

-- ----------------------------------------------------------------------------
-- 9. MESAJLAŞMA (ÖĞRETMEN ↔ ÖĞRENCİ & ÖĞRENCİ ↔ ÖĞRENCİ, DOSYA DESTEKLİ)
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.portal_send_message(
  p_token TEXT,
  p_recipient_username TEXT,
  p_body TEXT,
  p_file_name TEXT,
  p_file_mime TEXT,
  p_file_size INTEGER,
  p_file_data TEXT
)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE
  v_sender public.portal_users;
  v_rec public.portal_users;
  v_target TEXT := public._normalize_username(p_recipient_username);
BEGIN
  v_sender := public._require_session(p_token);

  IF v_target = '' THEN
    RAISE EXCEPTION 'Lütfen alıcı kullanıcı adını girin.';
  END IF;
  IF v_target = v_sender.username THEN
    RAISE EXCEPTION 'Kendinize mesaj gönderemezsiniz.';
  END IF;
  IF coalesce(btrim(p_body), '') = '' AND coalesce(p_file_data, '') = '' THEN
    RAISE EXCEPTION 'Mesaj metni yazın veya dosya ekleyin.';
  END IF;
  PERFORM public._validate_file(p_file_size, p_file_data);

  SELECT * INTO v_rec FROM public.portal_users WHERE username = v_target;
  IF v_rec.id IS NULL THEN
    RAISE EXCEPTION 'Belirtilen kullanıcı adına sahip kayıtlı kullanıcı bulunamadı.';
  END IF;

  INSERT INTO public.messages (
    sender_id, sender_username, recipient_id, recipient_username,
    body, file_name, file_mime, file_size, file_data
  ) VALUES (
    v_sender.id, v_sender.username, v_rec.id, v_rec.username,
    coalesce(btrim(p_body), ''), coalesce(p_file_name, ''),
    coalesce(p_file_mime, ''), coalesce(p_file_size, 0), coalesce(p_file_data, '')
  );

  IF v_sender.role = 'student' THEN
    INSERT INTO public.activity_logs (user_id, username, action_type, target_label)
    VALUES (
      v_sender.id, v_sender.username, 'message',
      CASE WHEN v_rec.role = 'admin' THEN 'Öğretmene mesaj gönderdi' ELSE 'Mesaj gönderdi: ' || v_rec.username END
    );
  END IF;

  RETURN jsonb_build_object('ok', true);
END;
$$;

-- Öğrenci sadece kendi gönderdiği/aldığı mesajları görür.
-- Yönetici (ercin) tüm mesajları (öğrenci-öğrenci dahil) görebilir.
CREATE OR REPLACE FUNCTION public.portal_get_messages(p_token TEXT)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE
  v_user public.portal_users;
BEGIN
  v_user := public._require_session(p_token);

  IF v_user.role = 'admin' THEN
    RETURN coalesce((
      SELECT jsonb_agg(jsonb_build_object(
        'id', id,
        'senderUsername', sender_username,
        'recipientUsername', recipient_username,
        'body', body,
        'fileName', file_name,
        'fileMime', file_mime,
        'fileSize', file_size,
        'fileData', file_data,
        'createdAt', created_at
      ) ORDER BY created_at DESC)
      FROM public.messages
    ), '[]'::jsonb);
  ELSE
    RETURN coalesce((
      SELECT jsonb_agg(jsonb_build_object(
        'id', id,
        'senderUsername', sender_username,
        'recipientUsername', recipient_username,
        'body', body,
        'fileName', file_name,
        'fileMime', file_mime,
        'fileSize', file_size,
        'fileData', file_data,
        'createdAt', created_at
      ) ORDER BY created_at DESC)
      FROM public.messages
      WHERE sender_id = v_user.id OR recipient_id = v_user.id
    ), '[]'::jsonb);
  END IF;
END;
$$;

-- ----------------------------------------------------------------------------
-- 10. ÖĞRENCİ TIKLAMA & AKTİF SÜRE TAKİBİ
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.portal_log_activity(
  p_token TEXT, p_action_type TEXT, p_target_label TEXT
)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE
  v_user public.portal_users;
BEGIN
  v_user := public._require_session(p_token);
  IF v_user.role = 'student' THEN
    INSERT INTO public.activity_logs (user_id, username, action_type, target_label)
    VALUES (v_user.id, v_user.username, left(coalesce(p_action_type, 'click'), 40), left(coalesce(p_target_label, ''), 180));
    UPDATE public.portal_users SET last_seen_at = now() WHERE id = v_user.id;
  END IF;
  RETURN jsonb_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.portal_ping_active(p_token TEXT, p_seconds INTEGER)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE
  v_user public.portal_users;
  v_add INTEGER := LEAST(GREATEST(coalesce(p_seconds, 0), 0), 60);
BEGIN
  v_user := public._require_session(p_token);
  IF v_user.role = 'student' AND v_add > 0 THEN
    UPDATE public.portal_users
    SET total_active_seconds = total_active_seconds + v_add,
        last_seen_at = now()
    WHERE id = v_user.id;
  END IF;
  RETURN jsonb_build_object('ok', true);
END;
$$;

-- Yönetici: Kayıtlı tüm öğrencileri, aktif sürelerini, mesaj/ödev sayılarını ve tıklama kayıtlarını görür
CREATE OR REPLACE FUNCTION public.portal_admin_get_students_overview(p_token TEXT)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
  PERFORM public._require_admin(p_token);
  RETURN jsonb_build_object(
    'students', coalesce((
      SELECT jsonb_agg(jsonb_build_object(
        'id', u.id,
        'username', u.username,
        'totalActiveSeconds', u.total_active_seconds,
        'lastSeenAt', u.last_seen_at,
        'createdAt', u.created_at,
        'submissionCount', (SELECT count(*) FROM public.homework_submissions hs WHERE hs.student_id = u.id),
        'messageCount', (SELECT count(*) FROM public.messages m WHERE m.sender_id = u.id OR m.recipient_id = u.id)
      ) ORDER BY u.last_seen_at DESC NULLS LAST, u.created_at DESC)
      FROM public.portal_users u
      WHERE u.role = 'student'
    ), '[]'::jsonb),
    'logs', coalesce((
      SELECT jsonb_agg(jsonb_build_object(
        'id', l.id,
        'username', l.username,
        'actionType', l.action_type,
        'targetLabel', l.target_label,
        'createdAt', l.created_at
      ) ORDER BY l.created_at DESC)
      FROM (SELECT * FROM public.activity_logs ORDER BY created_at DESC LIMIT 300) l
    ), '[]'::jsonb)
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.portal_admin_delete_student(p_token TEXT, p_user_id UUID)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
  PERFORM public._require_admin(p_token);
  DELETE FROM public.portal_users WHERE id = p_user_id AND role = 'student';
  RETURN jsonb_build_object('ok', true);
END;
$$;

-- ----------------------------------------------------------------------------
-- 11. RPC ÇALIŞTIRMA İZİNLERİ (ANON & AUTHENTICATED)
-- ----------------------------------------------------------------------------

GRANT EXECUTE ON FUNCTION public.portal_register_student(TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_login(TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_me(TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_logout(TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_get_public_data() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_save_setting(TEXT, BOOLEAN, INTEGER) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_add_game(TEXT, TEXT, TEXT, TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_delete_game(TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_add_tracked_student(TEXT, TEXT, TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_delete_tracked_student(TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_set_tracker_record(TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_add_homework(TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT, TEXT, TIMESTAMPTZ, TEXT, TEXT, INTEGER, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_toggle_homework(TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_delete_homework(TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_add_lesson_plan(TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, INTEGER, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_delete_lesson_plan(TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_add_resource(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, BOOLEAN, TEXT, TEXT, TEXT, INTEGER, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_delete_resource(TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_add_picker_student(TEXT, TEXT, TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_delete_picker_student(TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_save_picker_state(TEXT, BOOLEAN, BOOLEAN, JSONB, JSONB, TEXT, JSONB) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_submit_homework(TEXT, TEXT, TEXT, TEXT, TEXT, INTEGER, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_get_submissions(TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_grade_submission(TEXT, UUID, TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_send_message(TEXT, TEXT, TEXT, TEXT, TEXT, INTEGER, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_get_messages(TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_log_activity(TEXT, TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_ping_active(TEXT, INTEGER) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_admin_get_students_overview(TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.portal_admin_delete_student(TEXT, UUID) TO anon, authenticated;

-- İç yardımcı fonksiyonlara dışarıdan doğrudan çağrıyı engelle
REVOKE EXECUTE ON FUNCTION public._require_session(TEXT) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public._require_admin(TEXT) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public._validate_file(INTEGER, TEXT) FROM PUBLIC, anon, authenticated;

-- Şema önbelleğini yenile
NOTIFY pgrst, 'reload schema';
