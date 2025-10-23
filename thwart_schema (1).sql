-- THWART PROJECT: Complete PostgreSQL Schema
-- Compatible with Azure Database for PostgreSQL Flexible Server
-- Author: ChatGPT Assistant

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

CREATE TABLE passengers (
  passenger_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  first_name TEXT NOT NULL,
  middle_name TEXT,
  last_name TEXT NOT NULL,
  normalized_name TEXT GENERATED ALWAYS AS
(lower(regexp_replace(coalesce(first_name,'') || ' ' ||
coalesce(middle_name,'') || ' ' || coalesce(last_name,''), '\s+', ' ', 'g'))) STORED,
  date_of_birth DATE NOT NULL,
  gender TEXT,
  nationality CHAR(2),
  biometric_template BYTEA,
  safe_id TEXT UNIQUE,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);
CREATE INDEX idx_passengers_name_dob ON passengers (normalized_name, date_of_birth);

CREATE TABLE id_documents (
  document_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  passenger_id UUID REFERENCES passengers(passenger_id) ON DELETE CASCADE,
  doc_type TEXT,
  doc_number TEXT,
  issuing_country CHAR(2),
  expiration_date DATE,
  status TEXT DEFAULT 'current',
  added_at TIMESTAMPTZ DEFAULT now()
);
CREATE INDEX idx_id_documents_number ON id_documents (doc_number);

CREATE TABLE establishments (
  establishment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  type TEXT,
  airport_code TEXT,
  contact JSONB,
  created_at TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE scanner_devices (
  scanner_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  establishment_id UUID REFERENCES establishments(establishment_id),
  device_serial TEXT UNIQUE,
  public_key TEXT,
  status TEXT DEFAULT 'ACTIVE',
  last_heartbeat TIMESTAMPTZ
);

CREATE TABLE incidents (
  incident_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  passenger_id UUID REFERENCES passengers(passenger_id),
  incident_date TIMESTAMPTZ NOT NULL,
  airport_code TEXT,
  airline TEXT,
  flight_number TEXT,
  vendor_id UUID REFERENCES establishments(establishment_id),
  incident_type TEXT,
  severity SMALLINT,
  description TEXT,
  evidence_s3_keys JSONB,
  reported_by TEXT,
  created_at TIMESTAMPTZ DEFAULT now()
);
CREATE INDEX idx_incidents_passenger_date ON incidents (passenger_id, incident_date);

CREATE TABLE restrictions (
  restriction_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  passenger_id UUID REFERENCES passengers(passenger_id),
  start_date TIMESTAMPTZ NOT NULL,
  end_date TIMESTAMPTZ,
  reason TEXT,
  issued_by TEXT,
  status TEXT DEFAULT 'ACTIVE',
  created_at TIMESTAMPTZ DEFAULT now()
);
CREATE INDEX idx_restrictions_active ON restrictions (passenger_id) WHERE status = 'ACTIVE';

CREATE TABLE tokens (
  token_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  token_hash TEXT NOT NULL,
  passenger_id UUID,
  establishment_id UUID,
  scanner_id UUID,
  issued_at TIMESTAMPTZ DEFAULT now(),
  expires_at TIMESTAMPTZ,
  used BOOLEAN DEFAULT FALSE
);
CREATE INDEX idx_tokens_token_hash ON tokens (token_hash);

CREATE TABLE api_logs (
  log_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  timestamp TIMESTAMPTZ DEFAULT now(),
  endpoint TEXT,
  method TEXT,
  request_body JSONB,
  response_body JSONB,
  passenger_id UUID,
  establishment_id UUID,
  user_id UUID,
  remote_ip INET,
  result TEXT
);

CREATE OR REPLACE FUNCTION trigger_set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_passengers_updated_at
BEFORE UPDATE ON passengers
FOR EACH ROW
EXECUTE PROCEDURE trigger_set_updated_at();

-- End of THWART schema
