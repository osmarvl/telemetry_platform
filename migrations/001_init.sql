-- 1. Ent, 2. PK, 3. Rel, 4. FK, 5. Atr 6. ON DEL / UPD, 7. CHECK / UNIQUE / NOT NULL 8. Índex 9. Triggers 10. Data
-- Devices, Go API (ingestion layer), Kafka / Redis Streams, Workers (Rust), PostgreSQL + TimescaleDB, WebSockets / API Gateway, Dashboard
-- sudo apt update 
-- sudo apt install postgis postgresql-16-postgis
-- sudo -u postgres psql < init.sql
-- EXPLAIN ANALYZE - htop - iotop - cargo run --release

DROP DATABASE IF EXISTS telemetry_platform;
CREATE DATABASE telemetry_platform;

\c telemetry_platform

CREATE EXTENSION IF NOT EXISTS postgis;

--- Trigger * ---
CREATE OR REPLACE FUNCTION set_last_modified_at()
RETURNS TRIGGER AS
$$
BEGIN
    NEW.last_modified_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

--- Countries(completo) ---

CREATE TABLE countries (
	id SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code CHAR(2) NOT NULL,
    name VARCHAR(100) NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT ux_countries_code UNIQUE (code),
        CONSTRAINT chk_countries_code_upper
        CHECK (code = UPPER(TRIM(code)))
);

INSERT INTO countries (code, name) VALUES ('MX', 'México'),('CO', 'Colombia')
ON CONFLICT (code) DO NOTHING;

CREATE TRIGGER trg_countries_last_modified
BEFORE UPDATE ON countries
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- States(completo) ---

CREATE TABLE states (
    id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    country_id SMALLINT NOT NULL,
    code VARCHAR(10) NOT NULL,
    name VARCHAR(100) NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_states_country
        FOREIGN KEY (country_id)
        REFERENCES countries(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT ux_states_country_code
        UNIQUE (country_id, code),

    CONSTRAINT chk_states_code_not_empty
        CHECK (TRIM(code) <> ''),

    CONSTRAINT chk_states_code_upper
        CHECK (code = UPPER(TRIM(code))),

    CONSTRAINT chk_states_name_not_empty
        CHECK (TRIM(name) <> '')
);

INSERT INTO states (country_id, code, name)
SELECT c.id, s.code, s.name FROM countries c
JOIN ( VALUES
('AGU','Aguascalientes'), 
('BCN','Baja California'), 
('BCS','Baja California Sur'),
('CAM','Campeche'), 
('CHP','Chiapas'), 
('CHH','Chihuahua'), 
('CDMX','Ciudad de México'), 
('COA','Coahuila'), 
('COL','Colima'), 
('DUR','Durango'), 
('GUA','Guanajuato'), 
('GRO','Guerrero'), 
('HID','Hidalgo'), 
('JAL','Jalisco'), 
('MEX','Estado de México'), 
('MIC','Michoacán'), 
('MOR','Morelos'), 
('NAY','Nayarit'), 
('NLE','Nuevo León'), 
('OAX','Oaxaca'), 
('PUE','Puebla'), 
('QUE','Querétaro'), 
('ROO','Quintana Roo'), 
('SLP','San Luis Potosí'), 
('SIN','Sinaloa'), 
('SON','Sonora'), 
('TAB','Tabasco'), 
('TAM','Tamaulipas'), 
('TLA','Tlaxcala'), 
('VER','Veracruz'), 
('YUC','Yucatán'), 
('ZAC','Zacatecas')) AS s(code, name) ON c.code = 'MX'
ON CONFLICT (country_id, code) DO NOTHING;

INSERT INTO states (country_id, code, name)
SELECT c.id, s.code, s.name
FROM countries c
JOIN ( VALUES
('AMA','Amazonas'), 
('ANT','Antioquia'), 
('ARA','Arauca'), 
('ATL','Atlántico'), 
('BOL','Bolívar'),
('BOY','Boyacá'), 
('CAL','Caldas'), 
('CAQ','Caquetá'), 
('CAS','Casanare'), 
('CAU','Cauca'),
('CES','Cesar'), 
('CHO','Chocó'), 
('COR','Córdoba'), 
('CUN','Cundinamarca'), 
('GUA','Guainía'), 
('GUV','Guaviare'), 
('HUI','Huila'), 
('LAG','La Guajira'), 
('MAG','Magdalena'), 
('MET','Meta'), 
('NAR','Nariño'), 
('NSA','Norte de Santander'), 
('PUT','Putumayo'), 
('QUI','Quindío'), 
('RIS','Risaralda'), 
('SAP','San Andrés y Providencia'), 
('SAN','Santander'), 
('SUC','Sucre'), 
('TOL','Tolima'), 
('VAC','Valle del Cauca'), 
('VAU','Vaupés'), 
('VID','Vichada')) AS s(code, name) ON c.code = 'CO'
ON CONFLICT (country_id, code) DO NOTHING;

CREATE TRIGGER trg_states_last_modified
BEFORE UPDATE ON states
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- Tax Regimes(completo) ---

CREATE TABLE tax_regimes (
    id SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    country_id SMALLINT NOT NULL,
    code VARCHAR(20) NOT NULL,
    name VARCHAR(150) NOT NULL,
    description TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_tax_regimes_country
        FOREIGN KEY (country_id)
        REFERENCES countries(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT ux_tax_regimes_country_code
        UNIQUE (country_id, code),

    CONSTRAINT chk_tax_regimes_code_not_empty
        CHECK (TRIM(code) <> ''),

    CONSTRAINT chk_tax_regimes_code_upper
        CHECK (code = UPPER(TRIM(code))),

    CONSTRAINT chk_tax_regimes_name_not_empty
        CHECK (TRIM(name) <> '')
);

INSERT INTO tax_regimes (country_id, code, name, description)
SELECT c.id, r.code, r.name, r.description
FROM countries c
JOIN ( VALUES
('601','General de Ley Personas Morales','Empresas en régimen general'),
('603','Personas Morales con Fines no Lucrativos','Asociaciones y fundaciones'),
('605','Sueldos y Salarios','Personas físicas asalariadas'), 
('606','Arrendamiento','Ingresos por renta de inmuebles'),
('608','Demás ingresos','Otros ingresos no clasificados'), 
('610','Residentes en el extranjero','Ingresos desde el extranjero'),
('611','Ingresos por dividendos','Socios y accionistas'), 
('612','Personas Físicas con Actividades Empresariales','Negocios individuales'),
('614','Ingresos por intereses','Intereses bancarios'), 
('615','Régimen de los ingresos por obtención de premios','Lotería, rifas'),
('616','Sin obligaciones fiscales','No contribuyente'), 
('620','Sociedades Cooperativas','Cooperativas'),
('621','Incorporación Fiscal','Pequeños contribuyentes (RIF)'), 
('622','Actividades Agrícolas, Ganaderas, Silvícolas y Pesqueras','Sector primario'),
('623','Opcional para Grupos de Sociedades','Corporativos'), 
('624','Coordinados','Transporte principalmente'),
('625','Régimen de las Actividades Empresariales con ingresos a través de Plataformas Tecnológicas','Apps tipo Uber'),
('626','Régimen Simplificado de Confianza','RESICO personas físicas'), 
('628','Hidrocarburos','Sector energético'),
('629','De los Regímenes Fiscales Preferentes','Offshore'), 
('630','Enajenación de acciones en bolsa','Mercados financieros')
) AS r(code, name, description) ON c.code = 'MX'
ON CONFLICT (country_id, code) DO NOTHING;

INSERT INTO tax_regimes (country_id, code, name, description)
SELECT c.id, r.code, r.name, r.description
FROM countries c
JOIN ( VALUES
('ORD','Régimen Ordinario','Contribuyentes tradicionales'),
('SIMPLE','Régimen Simple de Tributación','Simplificado para pequeñas empresas'),
('NO_RESP_IVA','No Responsable de IVA','Antes régimen simplificado'), 
('RESP_IVA','Responsable de IVA','Obligado a recaudar IVA'),
('GRAN_CONTR','Gran Contribuyente','Clasificación especial DIAN'), 
('AUTO_RET','Autorretenedor','Retención propia'),
('EXENTO','Exento','No paga ciertos impuestos'), 
('NO_DECL','No Declarante','Sin obligación de declarar')
) AS r(code, name, description) ON c.code = 'CO'
ON CONFLICT (country_id, code) DO NOTHING;

CREATE TRIGGER trg_tax_regimes_last_modified
BEFORE UPDATE ON tax_regimes
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- Clients(completo) ---
CREATE TABLE clients (
    id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    parent_client_id INT,
    legal_name VARCHAR(255) NOT NULL,
    trade_name VARCHAR(255),
    tax_id VARCHAR(50) NOT NULL,
    address_line1 VARCHAR(255),
    country_id SMALLINT NOT NULL,
    state_id INT,
    tax_regime_id SMALLINT,
    postal_code VARCHAR(20),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_clients_parent
        FOREIGN KEY (parent_client_id)
        REFERENCES clients(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT fk_clients_country
        FOREIGN KEY (country_id)
        REFERENCES countries(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT fk_clients_state
        FOREIGN KEY (state_id)
        REFERENCES states(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT fk_clients_tax_regime
        FOREIGN KEY (tax_regime_id)
        REFERENCES tax_regimes(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT chk_clients_tax_id_length
        CHECK (LENGTH(TRIM(tax_id)) >= 5),

    CONSTRAINT chk_clients_not_self_parent
        CHECK (
            parent_client_id IS NULL
            OR parent_client_id <> id
        )
);

CREATE UNIQUE INDEX ux_clients_tax_id_country_active
    ON clients(tax_id, country_id)
    WHERE is_active = TRUE;

CREATE INDEX idx_clients_parent_active
    ON clients(parent_client_id)
    WHERE is_active = TRUE;

INSERT INTO clients (
    parent_client_id,
    legal_name,
    trade_name,
    tax_id,
    address_line1,
    country_id,
    state_id,
    tax_regime_id,
    postal_code
)
VALUES
(NULL,'Pruebas SA de CV','TINSA','TIN940512AB1','Av. Insurgentes Sur 2450',1,9,3,'01030'),
(1,'Pruebas 1','TIN Monterrey','TIM010203KL4','Av. Constitucion 450',1,19,3,'64000');

CREATE TRIGGER trg_clients_last_modified
BEFORE UPDATE ON clients
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- Client Settings(completo) ---

CREATE TABLE client_settings (
    client_id INT PRIMARY KEY,
    max_users INT NOT NULL DEFAULT 5,
    max_vehicles INT NOT NULL DEFAULT 10,
    allow_web_access BOOLEAN NOT NULL DEFAULT TRUE,
    allow_api_access BOOLEAN NOT NULL DEFAULT FALSE,
    timezone VARCHAR(100) NOT NULL DEFAULT 'UTC',
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_client_settings_client
        FOREIGN KEY (client_id)
        REFERENCES clients(id)
        ON DELETE CASCADE
        ON UPDATE CASCADE,

    CONSTRAINT chk_client_settings_max_users
        CHECK (max_users >= 1),

    CONSTRAINT chk_client_settings_max_vehicles
        CHECK (max_vehicles >= 0),

    CONSTRAINT chk_client_settings_timezone_not_empty
        CHECK (TRIM(timezone) <> '')
);

INSERT INTO client_settings (client_id, max_users, max_vehicles, allow_web_access, allow_api_access, timezone)
VALUES
(1, 50, 120, TRUE, TRUE, 'America/Mexico_City'),
(2, 25, 80, TRUE, FALSE, 'America/Mexico_City');

CREATE TRIGGER trg_client_settings_last_modified
BEFORE UPDATE ON client_settings
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- Contracts(completo) ---
CREATE TABLE contracts (
    id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    client_id INT NOT NULL,
    contract_number VARCHAR(50) NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE,
    notes TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_contracts_client
        FOREIGN KEY (client_id)
        REFERENCES clients(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT ux_contracts_contract_number
        UNIQUE (contract_number),

    CONSTRAINT chk_contracts_contract_number_not_empty
        CHECK (TRIM(contract_number) <> ''),

    CONSTRAINT chk_contracts_date_order
        CHECK (
            end_date IS NULL
            OR end_date >= start_date
        )
);

INSERT INTO contracts (client_id, contract_number, start_date, end_date, notes)
VALUES
(1,'CTR-2026-0001','2026-01-01','2027-01-01','Enterprise fleet management contract for northern operations.'),
(2,'CTR-2026-0002','2026-02-15','2027-02-15','Commercial logistics platform subscription.');

CREATE TRIGGER trg_contracts_last_modified
BEFORE UPDATE ON contracts
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- Payments(completo) ---
CREATE TABLE payment_methods (
    id SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code VARCHAR(30) NOT NULL UNIQUE,
    name VARCHAR(100) NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO payment_methods (code,name)
VALUES
('cash', 'Cash'),
('transfer', 'Bank Transfer'),
('credit_card', 'Credit Card'),
('debit_card', 'Debit Card'),
('paypal', 'PayPal');

CREATE TRIGGER trg_payment_methods_last_modified
BEFORE UPDATE ON payment_methods
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

CREATE TABLE payments (
    id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    contract_id INT NOT NULL,
    payment_method_id SMALLINT NOT NULL,
    payment_date DATE NOT NULL,
    amount NUMERIC(12,2) NOT NULL,
    currency_code CHAR(3) NOT NULL DEFAULT 'MXN',
    reference VARCHAR(100),
    notes TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_payments_contract
        FOREIGN KEY (contract_id)
        REFERENCES contracts(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT fk_payments_payment_method
        FOREIGN KEY (payment_method_id)
        REFERENCES payment_methods(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT chk_payments_amount_positive
        CHECK (amount > 0)
);

CREATE INDEX idx_payments_contract_id
ON payments(contract_id);

INSERT INTO payments (contract_id,payment_method_id,payment_date,amount,currency_code,reference,notes)
VALUES
(1,2,'2026-01-05',15000.00,'MXN','SPEI-845120','Initial annual contract payment.'),
(2,3,'2026-02-20',8200.50,'MXN','AUTH-CC-2201','Monthly logistics platform payment.');

CREATE TRIGGER trg_payments_last_modified
BEFORE UPDATE ON payments
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- Roles(completo) ---
CREATE TABLE roles (
    id SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code VARCHAR(50) NOT NULL UNIQUE,
    name VARCHAR(100) NOT NULL,
    description TEXT,
    is_system BOOLEAN NOT NULL DEFAULT FALSE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO roles (code,name,description,is_system)
VALUES
('ADMIN','Administrator','Full administrative access for the client account.',TRUE),
('MIRROR_ACCOUNT','Mirror Account','Restricted mirrored account for monitoring and operational visibility.',TRUE);

CREATE TRIGGER trg_roles_last_modified
BEFORE UPDATE ON roles
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- Permissions(completo) ---
CREATE TABLE permissions (
    id SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code VARCHAR(100) NOT NULL UNIQUE,
    name VARCHAR(150) NOT NULL,
    description TEXT,
    module VARCHAR(100),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO permissions (code,name,description,module)
VALUES
('CLIENTS_READ','Read Clients','Allows viewing client information.','clients'),
('CLIENTS_CREATE','Create Clients','Allows creating new clients.','clients'),
('CLIENTS_UPDATE','Update Clients','Allows updating client information.','clients'),
('CLIENTS_DELETE','Delete Clients','Allows disabling or deleting clients.','clients'),
('USERS_READ','Read Users','Allows viewing users.','users'),
('USERS_CREATE','Create Users','Allows creating new users.','users'),
('USERS_UPDATE','Update Users','Allows updating users.','users'),
('USERS_DELETE','Delete Users','Allows disabling or deleting users.','users');

CREATE TRIGGER trg_permissions_last_modified
BEFORE UPDATE ON permissions
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- Role Permissions(completo) ---
CREATE TABLE role_permissions (
    role_id SMALLINT NOT NULL,
    permission_id SMALLINT NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (role_id, permission_id),

    CONSTRAINT fk_role_permissions_role
        FOREIGN KEY (role_id)
        REFERENCES roles(id)
        ON DELETE CASCADE
        ON UPDATE CASCADE,

    CONSTRAINT fk_role_permissions_permission
        FOREIGN KEY (permission_id)
        REFERENCES permissions(id)
        ON DELETE CASCADE
        ON UPDATE CASCADE
);

INSERT INTO role_permissions (role_id,permission_id)
VALUES
(1, 1),(1, 2),(1, 3),(1, 4),(1, 5),(1, 6),(1, 7),(1, 8),(2, 1),(2, 5);

CREATE TRIGGER trg_role_permissions_last_modified
BEFORE UPDATE ON role_permissions
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- People(completo) ---
CREATE TABLE people (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    email VARCHAR(150) NOT NULL UNIQUE,
    phone VARCHAR(30),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_people_email_format
        CHECK (email = LOWER(TRIM(email))),

    CONSTRAINT chk_people_phone_length
        CHECK (
            phone IS NULL
            OR LENGTH(TRIM(phone)) >= 8
        )
);

INSERT INTO people (first_name,last_name,email,phone)
VALUES
('Osmar', 'Savage', 'osmar@gmail.com', '5512345678'),
('Carlos', 'Ramirez', 'carlos.ramirez@pruebas.com', '8112345678'),
('Ana', 'Lopez', 'ana.lopez@logistica.com', '5522334455'),
('Luis', 'Martinez', 'luis.martinez@taller.com', NULL),
('Maria', 'Gonzalez', 'maria.gonzalez@flota.com', '5533445566');

CREATE TRIGGER trg_people_last_modified
BEFORE UPDATE ON people
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- Users(completo) ---
CREATE TABLE users (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    person_id BIGINT NOT NULL UNIQUE,
    client_id INT NOT NULL,
    role_id SMALLINT NOT NULL,
    password_hash TEXT NOT NULL,
    last_login_at TIMESTAMPTZ,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_users_person
        FOREIGN KEY (person_id)
        REFERENCES people(id)
        ON DELETE CASCADE
        ON UPDATE CASCADE,

    CONSTRAINT fk_users_client
        FOREIGN KEY (client_id)
        REFERENCES clients(id)
        ON DELETE CASCADE
        ON UPDATE CASCADE,

    CONSTRAINT fk_users_role
        FOREIGN KEY (role_id)
        REFERENCES roles(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT chk_users_password_hash_not_empty
        CHECK (TRIM(password_hash) <> '')
);

CREATE UNIQUE INDEX ux_users_client_person_active
ON users(client_id, person_id)
WHERE is_active = TRUE;

INSERT INTO users (person_id,client_id,role_id,password_hash,last_login_at)
VALUES
(1, 1, 1, '$2b$12$A1b2C3d4E5f6G7h8I9j0KLMNOPQRSTUV', NOW()),
(2, 1, 2, '$2b$12$B2c3D4e5F6g7H8i9J0k1LMNOPQRSTUV', NULL),
(3, 2, 1, '$2b$12$C3d4E5f6G7h8I9j0K1l2LMNOPQRSTUV', NOW()),
(4, 2, 2, '$2b$12$D4e5F6g7H8i9J0k1L2m3LMNOPQRSTUV', NULL);

CREATE TRIGGER trg_users_last_modified
BEFORE UPDATE ON users
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- Drivers(completo) ---
CREATE TABLE drivers (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    person_id BIGINT NOT NULL UNIQUE,
    client_id INT NOT NULL,
    country_id SMALLINT NOT NULL,
    license_number VARCHAR(50) NOT NULL,
    notes TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_drivers_person
        FOREIGN KEY (person_id)
        REFERENCES people(id)
        ON DELETE CASCADE
        ON UPDATE CASCADE,

    CONSTRAINT fk_drivers_client
        FOREIGN KEY (client_id)
        REFERENCES clients(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT fk_drivers_country
        FOREIGN KEY (country_id)
        REFERENCES countries(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT chk_drivers_license_not_empty
        CHECK (TRIM(license_number) <> '')
);
INSERT INTO drivers (person_id,client_id,country_id,license_number,notes)
VALUES
(1, 1, 1, 'MEX-DRV-00123', 'Conductor de ruta urbana CDMX'),
(2, 1, 1, 'MEX-DRV-00456', 'Conductor de unidades pesadas'),
(3, 2, 2, 'COL-DRV-00987', 'Conductor Bogotá - logística urbana');

CREATE TRIGGER trg_drivers_last_modified
BEFORE UPDATE ON drivers
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- Technicians(completo) ---
CREATE TABLE technicians (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    person_id BIGINT NOT NULL UNIQUE,
    client_id INT NOT NULL,
    country_id SMALLINT NOT NULL,
    notes TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_technicians_person
        FOREIGN KEY (person_id)
        REFERENCES people(id)
        ON DELETE CASCADE
        ON UPDATE CASCADE,

    CONSTRAINT fk_technicians_client
        FOREIGN KEY (client_id)
        REFERENCES clients(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT fk_technicians_country
        FOREIGN KEY (country_id)
        REFERENCES countries(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE
);

INSERT INTO technicians (person_id,client_id,country_id,notes)
VALUES
(1, 1, 1, 'Instalador GPS senior - CDMX'),
(2, 1, 1, 'Soporte técnico en campo'),
(3, 2, 2, 'Técnico de mantenimiento Bogotá');

CREATE TRIGGER trg_technicians_last_modified
BEFORE UPDATE ON technicians
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- User Sessions(completo) ---
CREATE TABLE user_sessions (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id BIGINT NOT NULL,
    refresh_token_hash TEXT NOT NULL,
    expires_at TIMESTAMPTZ NOT NULL DEFAULT (NOW() + INTERVAL '30 minutes'),
    revoked_at TIMESTAMPTZ,
    ip_address INET,
    user_agent TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_user_sessions_user
        FOREIGN KEY (user_id)
        REFERENCES users(id)
        ON DELETE CASCADE
        ON UPDATE CASCADE,

    CONSTRAINT chk_user_sessions_token_not_empty
        CHECK (TRIM(refresh_token_hash) <> ''),

    CONSTRAINT chk_user_sessions_dates
        CHECK (expires_at > created_at)
);

CREATE INDEX idx_user_sessions_user_id
ON user_sessions(user_id);

CREATE INDEX idx_user_sessions_expires_at
ON user_sessions(expires_at);

INSERT INTO user_sessions (user_id,refresh_token_hash,revoked_at,ip_address,user_agent)
VALUES
(1,'7f8a91cbb2',NULL,'192.168.1.10','Mozilla/5.0 (Windows NT 10.0; Win64; x64) Chrome/136.0'),
(2,'9c2b84f1a7',NULL,'192.168.1.11','Mozilla/5.0 (X11; Linux x86_64) Firefox/125.0'),
(3,'3ab91fd77f',NULL,'10.0.0.15','Mozilla/5.0 (Macintosh; Intel Mac OS X 14_5) Safari/605.1.15');

CREATE TRIGGER trg_user_sessions_last_modified
BEFORE UPDATE ON user_sessions
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- Vehicle Types(completo) ---
CREATE TABLE vehicle_types (
    id SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code VARCHAR(50) NOT NULL UNIQUE,
    name VARCHAR(100) NOT NULL,
    description TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO vehicle_types (code,name,description)
VALUES 
('SEDAN', 'Sedan', 'Passenger sedan vehicle'),
('PICKUP', 'Pickup', 'Pickup truck'),
('TRUCK', 'Truck', 'Heavy cargo truck'),
('MOTORCYCLE', 'Motorcycle', 'Two-wheel vehicle'),
('BUS', 'Bus', 'Passenger transport bus'),
('VAN', 'Van', 'Cargo or passenger van');

CREATE TRIGGER trg_vehicle_types_last_modified
BEFORE UPDATE ON vehicle_types
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- Vehicle Brands(completo) ---
CREATE TABLE vehicle_brands (
    id SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code VARCHAR(50) NOT NULL UNIQUE,
    name VARCHAR(100) NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO vehicle_brands (code, name)
VALUES
('TOYOTA', 'Toyota'),
('NISSAN', 'Nissan'),
('CHEVROLET', 'Chevrolet'),
('FORD', 'Ford'),
('KENWORTH', 'Kenworth'),
('FREIGHTLINER', 'Freightliner');

CREATE TRIGGER trg_vehicle_brands_last_modified
BEFORE UPDATE ON vehicle_brands
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- Vehicles(completo) ---
CREATE TABLE vehicles (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    client_id INT NOT NULL,
    vehicle_type_id SMALLINT,
    vehicle_brand_id SMALLINT,
    plate VARCHAR(20) NOT NULL,
    model VARCHAR(100) NOT NULL,
    model_year SMALLINT,
    color VARCHAR(50),
    odometer_base_km NUMERIC(12,2) NOT NULL DEFAULT 0,
    hourmeter_base_hours NUMERIC(12,2) NOT NULL DEFAULT 0,
    notes TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_vehicles_client
        FOREIGN KEY (client_id)
        REFERENCES clients(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT fk_vehicles_vehicle_type
        FOREIGN KEY (vehicle_type_id)
        REFERENCES vehicle_types(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT fk_vehicles_vehicle_brand
        FOREIGN KEY (vehicle_brand_id)
        REFERENCES vehicle_brands(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT ux_vehicles_client_plate
        UNIQUE (client_id, plate),

    CONSTRAINT chk_vehicles_plate_not_empty
        CHECK (TRIM(plate) <> ''),

    CONSTRAINT chk_vehicles_model_not_empty
        CHECK (TRIM(model) <> '')
);

INSERT INTO vehicles (client_id,vehicle_type_id,vehicle_brand_id,plate,model,model_year,color,odometer_base_km,hourmeter_base_hours,notes)
VALUES
(1,1,1,'ABC-123-A','Corolla',2022,'White',45231.50,1200.75,'Unidad operativa CDMX'),
(1,2,4,'PICK-450','Ranger',2021,'Black',78210.00,3400.20,'Pickup para supervisión técnica'),
(2,3,5,'TRK-9087','T680',2020,'Blue',185432.80,9200.50,'Tractocamión de carga pesada');

CREATE TRIGGER trg_vehicles_last_modified
BEFORE UPDATE ON vehicles
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- GPS Devices (Completo) ---
CREATE TABLE gps_devices (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    vehicle_id BIGINT UNIQUE,
    imei VARCHAR(20) NOT NULL UNIQUE,
    serial_number VARCHAR(100),
    model VARCHAR(100) NOT NULL,
    manufacturer VARCHAR(100) NOT NULL,
    sim_number VARCHAR(30),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_gps_devices_vehicle
        FOREIGN KEY (vehicle_id)
        REFERENCES vehicles(id)
        ON DELETE SET NULL
        ON UPDATE CASCADE
);

INSERT INTO gps_devices (vehicle_id,imei,serial_number,model,manufacturer,sim_number)
VALUES
(1,'352094083451220','FMC130MX001','FMC130','Teltonika','8952012345678901234'),
(2,'352094083451221','FMC130MX002','FMC130','Teltonika','8952012345678901235'),
(3,'352094083451222','FMC130CO001','FMC130','Teltonika','8952023456789012345');

CREATE TRIGGER trg_gps_devices_last_modified
BEFORE UPDATE ON gps_devices
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- Event Types (Completo) ---
CREATE TABLE event_types (
    id SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code VARCHAR(50) NOT NULL UNIQUE,
    name VARCHAR(100) NOT NULL,
    description TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO event_types (code,name,description)
VALUES
('GPS', 'GPS Position', 'Periodic GPS telemetry'),
('IGNITION_ON', 'Ignition On', 'Vehicle ignition turned on'),
('IGNITION_OFF', 'Ignition Off', 'Vehicle ignition turned off'),
('GEOFENCE_ENTER', 'Geofence Enter', 'Vehicle entered geofence'),
('GEOFENCE_EXIT', 'Geofence Exit', 'Vehicle exited geofence'),
('OVERSPEED', 'Overspeed', 'Vehicle exceeded speed limit'),
('ENGINE_BLOCKED', 'Engine Blocked', 'Remote engine immobilization'),
('ENGINE_UNBLOCKED', 'Engine Unblocked', 'Remote engine restored'),
('LOW_BATTERY', 'Low Battery', 'Low battery detected'),
('SOS', 'SOS Alert', 'Emergency button activated'),
('TOWING', 'Towing Detected', 'Possible towing movement detected'),
('DEVICE_RESET', 'Device Reset', 'GPS device restarted'),
('BUFFER_CLEARED', 'Buffer Cleared', 'GPS device buffer cleared');

CREATE TRIGGER trg_event_types_last_modified
BEFORE UPDATE ON event_types
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- Vehicle Events (Completo) ---
CREATE TABLE vehicle_events (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    vehicle_id BIGINT NOT NULL,
    gps_device_id BIGINT,
    event_type_id SMALLINT NOT NULL,
    latitude NUMERIC(10,7) NOT NULL,
    longitude NUMERIC(10,7) NOT NULL,
    location GEOGRAPHY(POINT, 4326) NOT NULL,
    speed_kph NUMERIC(10,2),
    satellites SMALLINT,
    battery_percentage SMALLINT,
    battery_voltage NUMERIC(5,2),
    event_timestamp TIMESTAMPTZ NOT NULL,
    received_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_vehicle_events_vehicle
        FOREIGN KEY (vehicle_id)
        REFERENCES vehicles(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT fk_vehicle_events_gps_device
        FOREIGN KEY (gps_device_id)
        REFERENCES gps_devices(id)
        ON DELETE SET NULL
        ON UPDATE CASCADE,

    CONSTRAINT fk_vehicle_events_event_type
        FOREIGN KEY (event_type_id)
        REFERENCES event_types(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE
);

CREATE INDEX idx_vehicle_events_vehicle_timestamp
ON vehicle_events(vehicle_id, event_timestamp DESC);

CREATE INDEX idx_vehicle_events_timestamp
ON vehicle_events(event_timestamp DESC);

CREATE INDEX idx_vehicle_events_gps_device
ON vehicle_events(gps_device_id);

CREATE INDEX idx_vehicle_events_event_type
ON vehicle_events(event_type_id);

CREATE INDEX idx_vehicle_events_location
ON vehicle_events
USING GIST(location);

INSERT INTO vehicle_events (vehicle_id,gps_device_id,event_type_id,latitude,longitude,location,speed_kph,satellites,battery_percentage,battery_voltage,event_timestamp)
VALUES
(1,1,1,19.4326080,-99.1332090,ST_SetSRID(ST_MakePoint(-99.1332090, 19.4326080),4326)::GEOGRAPHY,68.50,12,87,12.45,NOW()),
(2,2,6,25.6866142,-100.3161126,ST_SetSRID(ST_MakePoint(-100.3161126, 25.6866142),4326)::GEOGRAPHY,112.30,10,74,12.10,NOW()),
(3,3,7,4.7110000,-74.0721000,ST_SetSRID(ST_MakePoint(-74.0721000, 4.7110000),4326)::GEOGRAPHY,0,9,65,11.90,NOW());

CREATE TRIGGER trg_vehicle_events_last_modified
BEFORE UPDATE ON vehicle_events
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- Vehicle Last Positions (Completo) ---
CREATE OR REPLACE FUNCTION sync_vehicle_last_position()
RETURNS TRIGGER AS
$$
BEGIN
    INSERT INTO vehicle_last_positions (
        vehicle_id,
        vehicle_event_id,
        updated_at
    )
    VALUES (
        NEW.vehicle_id,
        NEW.id,
        NOW()
    )

    ON CONFLICT (vehicle_id)
    DO UPDATE SET
        vehicle_event_id = EXCLUDED.vehicle_event_id,
        updated_at = NOW();

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TABLE vehicle_last_positions (
    vehicle_id BIGINT PRIMARY KEY,
    vehicle_event_id BIGINT NOT NULL UNIQUE,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_vehicle_last_positions_vehicle
        FOREIGN KEY (vehicle_id)
        REFERENCES vehicles(id)
        ON DELETE CASCADE
        ON UPDATE CASCADE,

    CONSTRAINT fk_vehicle_last_positions_event
        FOREIGN KEY (vehicle_event_id)
        REFERENCES vehicle_events(id)
        ON DELETE CASCADE
        ON UPDATE CASCADE
);

INSERT INTO vehicle_last_positions (vehicle_id,vehicle_event_id)
VALUES
(1, 1),
(2, 2),
(3, 3);

CREATE TRIGGER trg_vehicle_last_positions_last_modified
BEFORE UPDATE ON vehicle_last_positions
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

CREATE TRIGGER trg_sync_vehicle_last_position
AFTER INSERT ON vehicle_events
FOR EACH ROW
EXECUTE FUNCTION sync_vehicle_last_position();

--- Geofences (Completo) ---
CREATE TABLE geofences (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    client_id INT NOT NULL,
    name VARCHAR(150) NOT NULL,
    description TEXT,
    geometry GEOGRAPHY(POLYGON, 4326) NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_geofences_client
        FOREIGN KEY (client_id)
        REFERENCES clients(id)
        ON DELETE CASCADE
        ON UPDATE CASCADE
);

CREATE INDEX idx_geofences_client
ON geofences(client_id);

CREATE INDEX idx_geofences_geometry
ON geofences
USING GIST(geometry);

CREATE TRIGGER trg_geofences_last_modified
BEFORE UPDATE ON geofences
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- Routes(completo) ---
CREATE TABLE routes (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    client_id INT NOT NULL,
    vehicle_id BIGINT,
    code VARCHAR(50),
    name VARCHAR(150) NOT NULL,
    description TEXT,
    start_point GEOGRAPHY(POINT, 4326),
    end_point GEOGRAPHY(POINT, 4326),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_routes_client
        FOREIGN KEY (client_id)
        REFERENCES clients(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT fk_routes_vehicle
        FOREIGN KEY (vehicle_id)
        REFERENCES vehicles(id)
        ON DELETE SET NULL
        ON UPDATE CASCADE
);

INSERT INTO routes (client_id,vehicle_id,code,name,description,start_point,end_point)
VALUES
(1,1,'CDMX-NORTE-01','Ruta Norte CDMX','Ruta de monitoreo en zona norte de Ciudad de México',ST_SetSRID(
    ST_MakePoint(-99.2090000, 19.4845000),4326)::GEOGRAPHY,
    ST_SetSRID(ST_MakePoint(-99.0721000, 19.5328000),4326)::GEOGRAPHY),
(1,2,'MTY-CENTRO-01','Ruta Centro Monterrey','Ruta urbana de entregas en Monterrey',ST_SetSRID(
    ST_MakePoint(-100.3712000, 25.6866000),4326)::GEOGRAPHY,
    ST_SetSRID(ST_MakePoint(-100.3161000, 25.6751000),4326)::GEOGRAPHY);

CREATE TRIGGER trg_routes_last_modified
BEFORE UPDATE ON routes
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- Route Points(completo) ---
CREATE TABLE route_points (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    route_id BIGINT NOT NULL,
    sequence_number INT NOT NULL,
    latitude NUMERIC(10,7) NOT NULL,
    longitude NUMERIC(10,7) NOT NULL,
    location GEOGRAPHY(POINT, 4326) NOT NULL,
    radius_meters NUMERIC(10,2),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_route_points_route
        FOREIGN KEY (route_id)
        REFERENCES routes(id)
        ON DELETE CASCADE
        ON UPDATE CASCADE
);

INSERT INTO route_points (route_id,sequence_number,latitude,longitude,location,radius_meters)
VALUES
(1,1,19.4845000,-99.2090000,ST_SetSRID(ST_MakePoint(-99.2090000, 19.4845000),4326)::GEOGRAPHY,100),
(1,2,19.5102000,-99.1703000,ST_SetSRID(ST_MakePoint(-99.1703000, 19.5102000),4326)::GEOGRAPHY,80),
(1,3,19.5328000,-99.0721000,ST_SetSRID(ST_MakePoint(-99.0721000, 19.5328000),4326)::GEOGRAPHY,120);

CREATE TRIGGER trg_route_points_last_modified
BEFORE UPDATE ON route_points
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- Notifications(completo) ---
CREATE TABLE notifications (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    vehicle_event_id BIGINT NOT NULL,
    vehicle_id BIGINT NOT NULL,
    title VARCHAR(150) NOT NULL,
    message TEXT NOT NULL,
    is_read BOOLEAN NOT NULL DEFAULT FALSE,
    sent_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    read_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_notifications_vehicle_event
        FOREIGN KEY (vehicle_event_id)
        REFERENCES vehicle_events(id)
        ON DELETE CASCADE
        ON UPDATE CASCADE,

    CONSTRAINT fk_notifications_vehicle
        FOREIGN KEY (vehicle_id)
        REFERENCES vehicles(id)
        ON DELETE CASCADE
        ON UPDATE CASCADE
);
CREATE INDEX idx_notifications_vehicle
ON notifications(vehicle_id);

CREATE INDEX idx_notifications_sent_at
ON notifications(sent_at DESC);

CREATE INDEX idx_notifications_is_read
ON notifications(is_read);

CREATE TRIGGER trg_notifications_last_modified
BEFORE UPDATE ON notifications
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- Service Types (Completo) ---
CREATE TABLE service_types (
    id SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code VARCHAR(50) NOT NULL,
    name VARCHAR(100) NOT NULL,
    description TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT ux_service_types_code
        UNIQUE (code),

    CONSTRAINT chk_service_types_code_upper
        CHECK (code = UPPER(TRIM(code))),

    CONSTRAINT chk_service_types_name_not_empty
        CHECK (TRIM(name) <> '')
);

CREATE INDEX idx_service_types_active
ON service_types(is_active);

INSERT INTO service_types (code, name, description)
VALUES
('GPS_REPAIR', 'GPS Repair', 'GPS device diagnostics and repair'),
('PREVENTIVE_MAINTENANCE', 'Preventive Maintenance', 'Scheduled preventive maintenance'),
('DEVICE_INSTALLATION', 'Device Installation', 'GPS device installation'),
('ANTENNA_REPAIR', 'Antenna Repair', 'GPS/GSM antenna inspection and repair');

CREATE TRIGGER trg_service_types_last_modified
BEFORE UPDATE ON service_types
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

--- Service Orders (Completo) ---
CREATE TABLE service_orders (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    client_id INT NOT NULL,
    vehicle_id BIGINT NOT NULL,
    technician_id BIGINT,
    service_type_id SMALLINT NOT NULL,
    requested_by_user_id BIGINT,
    ticket_number VARCHAR(50),
    title VARCHAR(200) NOT NULL,
    description TEXT,
    requested_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    assigned_at TIMESTAMPTZ,
    started_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    resolution_notes TEXT,
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_service_orders_client
        FOREIGN KEY (client_id)
        REFERENCES clients(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT fk_service_orders_vehicle
        FOREIGN KEY (vehicle_id)
        REFERENCES vehicles(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT fk_service_orders_technician
        FOREIGN KEY (technician_id)
        REFERENCES technicians(id)
        ON DELETE SET NULL
        ON UPDATE CASCADE,

    CONSTRAINT fk_service_orders_service_type
        FOREIGN KEY (service_type_id)
        REFERENCES service_types(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT fk_service_orders_requested_by
        FOREIGN KEY (requested_by_user_id)
        REFERENCES users(id)
        ON DELETE SET NULL
        ON UPDATE CASCADE,

    CONSTRAINT chk_service_orders_title_not_empty
        CHECK (TRIM(title) <> '')
);

CREATE INDEX idx_service_orders_vehicle
ON service_orders(vehicle_id);

CREATE INDEX idx_service_orders_client
ON service_orders(client_id);

CREATE INDEX idx_service_orders_technician
ON service_orders(technician_id);

CREATE INDEX idx_service_orders_requested_at
ON service_orders(requested_at DESC);

INSERT INTO service_orders (client_id,vehicle_id,technician_id,service_type_id,requested_by_user_id,ticket_number,title,description,assigned_at,started_at,completed_at,resolution_notes)
VALUES
(1,1,1,1,1,'SRV-20260522-0001','GPS device not reporting','Vehicle stopped sending telemetry.',NOW() - INTERVAL '40 minutes',NOW() - INTERVAL '35 minutes',NULL,NULL),
(1,2,2,4,1,'SRV-20260522-0002','GPS antenna inspection','Weak GPS signal detected intermittently during route.',NOW() - INTERVAL '40 minutes',NOW() - INTERVAL '35 minutes',NULL,NULL);

CREATE TRIGGER trg_service_orders_last_modified
BEFORE UPDATE ON service_orders
FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();