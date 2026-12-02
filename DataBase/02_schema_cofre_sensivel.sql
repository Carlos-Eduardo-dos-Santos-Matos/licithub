-- =====================================================================
-- 02_schema_cofre_sensivel.sql — MySQL 8.0.16+
-- ---------------------------------------------------------------------
-- COFRE ISOLADO DE DADOS SENSÍVEIS E CONFORMIDADE LEGAL (LGPD & MARCO CIVIL)
-- Referências legais:
--   • Lei nº 13.709/2018 (LGPD): Arts. 6º (minimização/segurança), 7º e 8º
--     (consentimento granular e revogável), 9º (transparência), 16 e 18
--     (portabilidade, correção, eliminação/anonimização), 37 (registro de
--     operações) e 46 (medidas técnicas de segurança e criptografia).
--   • Lei nº 12.965/2014 (Marco Civil da Internet): Art. 15 (guarda segura
--     de registros de acesso a aplicações).
--
-- Princípios arquiteturais de Cibersegurança aplicados:
--   1. Isolamento de banco: base `db_licitacoes_cofre` separada da base
--      operacional `db_licitacoes`, sem Foreign Keys cruzadas.
--   2. Pseudonimização: vínculo exclusivamente por `cd_cofre_uuid` (UUID v4).
--   3. Criptografia Autenticada em Repouso (Application-Level Encryption):
--      colunas `ct_*` gravadas como LONGBLOB cifrado com AES-256-GCM + AAD.
--   4. Blind Index: busca determinística de CNPJ/CPF apenas por HMAC-SHA256.
--   5. Menor Privilégio e Imutabilidade de Auditoria: usuário dedicado sem
--      DDL (DROP/ALTER) e sem UPDATE/DELETE na tabela `tb_cofre_auditoria`.
-- =====================================================================

CREATE DATABASE IF NOT EXISTS db_licitacoes_cofre
  CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;

USE db_licitacoes_cofre;

-- =====================================================================
-- 1. ENVELOPE CRIPTOGRÁFICO DA EMPRESA E DO RESPONSÁVEL LEGAL
-- =====================================================================
CREATE TABLE IF NOT EXISTS tb_cofre_empresas (
  id_cofre                 BIGINT       NOT NULL AUTO_INCREMENT,
  cd_cofre_uuid            CHAR(36)     NOT NULL COMMENT 'Identificador pseudonimizado vinculado à empresa',
  hs_cnpj_blind            CHAR(64)     NOT NULL COMMENT 'HMAC-SHA256 do CNPJ normalizado (blind index)',
  hs_cpf_responsavel_blind CHAR(64)     NULL     COMMENT 'HMAC-SHA256 do CPF do responsável legal',
  ct_dados_identificacao   LONGBLOB     NOT NULL COMMENT 'AES-256-GCM: dados cadastrais, fiscais e endereço completo',
  ct_dados_responsavel     LONGBLOB     NOT NULL COMMENT 'AES-256-GCM: nome, CPF, cargo, e-mail e telefone do representante',
  ct_dados_estrategicos    LONGBLOB     NOT NULL COMMENT 'AES-256-GCM: capital social, tickets, margem alvo, CNAEs e certidões',
  nr_versao_chave          SMALLINT     NOT NULL DEFAULT 1 COMMENT 'Suporte a rotação de chave criptográfica',
  fl_onboarding_concluido  TINYINT(1)   NOT NULL DEFAULT 0,
  fl_anonimizado           TINYINT(1)   NOT NULL DEFAULT 0 COMMENT '1 = dados sensíveis destruídos por solicitação LGPD',
  dh_criacao               DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  dh_atualizacao           DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  dh_anonimizacao          DATETIME     NULL,
  PRIMARY KEY (id_cofre),
  UNIQUE KEY uq_cofre_uuid (cd_cofre_uuid),
  UNIQUE KEY uq_cofre_cnpj_blind (hs_cnpj_blind),
  KEY ix_cofre_cpf_blind (hs_cpf_responsavel_blind)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- =====================================================================
-- 2. REGISTRO DE CONSENTIMENTOS E ASSINATURA ELETRÔNICA DE TERMOS (LGPD Art. 8º)
-- =====================================================================
CREATE TABLE IF NOT EXISTS tb_cofre_consentimentos (
  id_consentimento    BIGINT       NOT NULL AUTO_INCREMENT,
  cd_cofre_uuid       CHAR(36)     NOT NULL,
  tp_finalidade       ENUM(
                        'TERMOS_USO_E_CONDICOES',
                        'POLITICA_PRIVACIDADE_LGPD',
                        'PERFILAMENTO_LICITACOES',
                        'COMUNICACOES_ALERTAS'
                      )            NOT NULL,
  vs_termo            VARCHAR(30)  NOT NULL COMMENT 'Ex.: v1.0-2026',
  hs_texto_termo      CHAR(64)     NOT NULL COMMENT 'SHA-256 do texto integral aceito pelo titular',
  nm_assinante        VARCHAR(150) NULL     COMMENT 'Nome declarado no aceite eletrônico dos Termos',
  fl_concedido        TINYINT(1)   NOT NULL DEFAULT 1,
  ds_ip_mascarado     VARCHAR(45)  NULL     COMMENT 'IP truncado/mascarado (minimização LGPD)',
  hs_ip_origem        CHAR(64)     NULL     COMMENT 'HMAC-SHA256 do IP (Marco Civil Art. 15)',
  ds_user_agent       VARCHAR(255) NULL,
  dh_registro         DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  dh_revogacao        DATETIME     NULL,
  PRIMARY KEY (id_consentimento),
  KEY ix_consentimentos_uuid_finalidade (cd_cofre_uuid, tp_finalidade, dh_registro)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- =====================================================================
-- 3. TRILHA DE AUDITORIA IMUTÁVEL (APPEND-ONLY — LGPD Art. 37 & 46)
-- Importante: NUNCA gravar dados sensíveis em texto puro em ds_detalhe.
-- =====================================================================
CREATE TABLE IF NOT EXISTS tb_cofre_auditoria (
  id_auditoria    BIGINT       NOT NULL AUTO_INCREMENT,
  cd_cofre_uuid   CHAR(36)     NOT NULL,
  id_usuario_ator BIGINT       NOT NULL,
  tp_operacao     ENUM(
                    'CRIACAO_COFRE',
                    'CONCLUIR_ONBOARDING',
                    'LEITURA_PERFIL',
                    'ATUALIZACAO_PERFIL',
                    'ASSINATURA_TERMOS_CONSENTIMENTO',
                    'REVOGACAO_CONSENTIMENTO',
                    'EXPORTACAO_PORTABILIDADE',
                    'ANONIMIZACAO_EXCLUSAO'
                  )            NOT NULL,
  ds_detalhe      VARCHAR(300) NULL COMMENT 'Apenas metadados operacionais, sem PII',
  hs_ip_origem    CHAR(64)     NULL,
  ds_user_agent   VARCHAR(255) NULL,
  dh_ocorrencia   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id_auditoria),
  KEY ix_auditoria_uuid_data (cd_cofre_uuid, dh_ocorrencia),
  KEY ix_auditoria_usuario_data (id_usuario_ator, dh_ocorrencia)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- =====================================================================
-- 4. USUÁRIO DE BANCO DE MENOR PRIVILÉGIO (HARDENING)
-- Em produção, substitua a senha por segredo gerenciado via Vault/ENV.
-- =====================================================================
CREATE USER IF NOT EXISTS 'licithub_cofre_app'@'localhost'
  IDENTIFIED BY 'Cofre@LicitHub_Dev_2026!';

GRANT SELECT, INSERT, UPDATE
  ON db_licitacoes_cofre.tb_cofre_empresas
  TO 'licithub_cofre_app'@'localhost';

GRANT SELECT, INSERT, UPDATE
  ON db_licitacoes_cofre.tb_cofre_consentimentos
  TO 'licithub_cofre_app'@'localhost';

-- Trilha de auditoria estritamente APPEND-ONLY (sem UPDATE e sem DELETE)
GRANT SELECT, INSERT
  ON db_licitacoes_cofre.tb_cofre_auditoria
  TO 'licithub_cofre_app'@'localhost';

FLUSH PRIVILEGES;
