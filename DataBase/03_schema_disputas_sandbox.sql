-- =====================================================================
-- 03_schema_disputas_sandbox.sql — MySQL 8.0.16+
-- ---------------------------------------------------------------------
-- MÓDULO SANDBOX SIMULADOR DE PREGÃO ELETRÔNICO (SALA DE DISPUTA AO VIVO)
-- Base normativa simulada:
--   • Lei nº 14.133/2021 (Nova Lei de Licitações e Contratos Administrativos)
--   • IN SEGES/ME nº 73/2022 (Critério de menor preço — Modo de Disputa Aberto,
--     intervalo mínimo entre lances, prorrogação automática nos minutos finais
--     e anonimização dos licitantes durante a etapa competitiva).
-- =====================================================================

USE db_licitacoes;

CREATE TABLE IF NOT EXISTS tb_disputas_salas (
  id_sala                  BIGINT        NOT NULL AUTO_INCREMENT,
  id_licitacao             BIGINT        NOT NULL COMMENT 'Edital vigente real do PNCP em tb_licitacoes',
  id_empresa_criadora      BIGINT        NOT NULL,
  tp_modo_tempo            ENUM('DEMO_90S','RAPIDO_45S','OFICIAL_10M') NOT NULL DEFAULT 'DEMO_90S',
  st_sala                  ENUM('ABERTA','EM_PRORROGACAO','ENCERRADA','CANCELADA') NOT NULL DEFAULT 'ABERTA',
  vl_referencia            DECIMAL(15,2) NOT NULL COMMENT 'Valor estimado do edital (ou base informada quando sigiloso)',
  vl_intervalo_minimo      DECIMAL(15,2) NOT NULL COMMENT 'Redução mínima exigida para cobrir o 1º colocado (IN 73/2022)',
  nr_janela_prorrogacao_s  INT           NOT NULL DEFAULT 20 COMMENT 'Segundos finais em que novo lance aciona prorrogação',
  nr_duracao_prorrogacao_s INT           NOT NULL DEFAULT 20 COMMENT 'Segundos adicionados/reiniciados na prorrogação automática',
  nr_prorrogacoes          INT           NOT NULL DEFAULT 0,
  fl_funil_sincronizado    TINYINT(1)    NOT NULL DEFAULT 0 COMMENT '1 = resultado final já sincronizado no Funil dos participantes',
  dh_abertura              DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  dh_fim_previsto          DATETIME      NOT NULL,
  dh_encerramento          DATETIME      NULL,
  PRIMARY KEY (id_sala),
  KEY ix_disputas_salas_licitacao_status (id_licitacao, st_sala),
  KEY ix_disputas_salas_status_fim (st_sala, dh_fim_previsto),
  CONSTRAINT fk_disputas_salas_licitacoes FOREIGN KEY (id_licitacao) REFERENCES tb_licitacoes (id_licitacao),
  CONSTRAINT fk_disputas_salas_empresas   FOREIGN KEY (id_empresa_criadora) REFERENCES tb_empresas (id_empresa)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS tb_disputas_participantes (
  id_participante         BIGINT        NOT NULL AUTO_INCREMENT,
  id_sala                 BIGINT        NOT NULL,
  id_empresa              BIGINT        NULL COMMENT 'NULL = concorrente virtual de mercado; preenchido = cliente real LicitHub',
  id_usuario_operador     BIGINT        NULL,
  cd_apelido_anonimo      VARCHAR(30)   NOT NULL COMMENT 'Código exibido durante a disputa (ex.: FORNECEDOR #01)',
  nm_razao_social         VARCHAR(200)  NOT NULL COMMENT 'Revelado na Ata Final após st_sala = ENCERRADA',
  tp_porte                VARCHAR(15)   NOT NULL DEFAULT 'EPP',
  tp_perfil_bot           ENUM('HUMANO','CONSERVADOR','COMPETITIVO','AGRESSIVO') NOT NULL DEFAULT 'HUMANO',
  vl_proposta_inicial     DECIMAL(15,2) NOT NULL,
  vl_ultimo_lance         DECIMAL(15,2) NOT NULL,
  vl_piso_oculto_bot      DECIMAL(15,2) NULL COMMENT 'Stop-loss interno exclusivo dos bots de mercado (nunca exposto na API)',
  dh_ultimo_lance         DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  dh_proximo_turno_bot    DATETIME      NULL,
  PRIMARY KEY (id_participante),
  UNIQUE KEY uq_disputas_participante_empresa (id_sala, id_empresa),
  KEY ix_disputas_participantes_sala_valor (id_sala, vl_ultimo_lance, dh_ultimo_lance),
  CONSTRAINT fk_disputas_part_salas    FOREIGN KEY (id_sala)    REFERENCES tb_disputas_salas (id_sala) ON DELETE CASCADE,
  CONSTRAINT fk_disputas_part_empresas FOREIGN KEY (id_empresa) REFERENCES tb_empresas (id_empresa)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS tb_disputas_lances (
  id_lance               BIGINT        NOT NULL AUTO_INCREMENT,
  id_sala                BIGINT        NOT NULL,
  id_participante        BIGINT        NOT NULL,
  vl_lance               DECIMAL(15,2) NOT NULL,
  tp_origem              ENUM('PROPOSTA_INICIAL','MANUAL_HUMANO','BOT_MERCADO','ROBO_CLIENTE') NOT NULL,
  fl_acionou_prorrogacao TINYINT(1)    NOT NULL DEFAULT 0,
  dh_lance               DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id_lance),
  KEY ix_disputas_lances_sala_data (id_sala, dh_lance DESC, id_lance DESC),
  CONSTRAINT fk_disputas_lances_salas FOREIGN KEY (id_sala)         REFERENCES tb_disputas_salas (id_sala) ON DELETE CASCADE,
  CONSTRAINT fk_disputas_lances_part  FOREIGN KEY (id_participante) REFERENCES tb_disputas_participantes (id_participante) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS tb_disputas_mensagens (
  id_mensagem BIGINT       NOT NULL AUTO_INCREMENT,
  id_sala     BIGINT       NOT NULL,
  tp_evento   ENUM('ABERTURA','NOVO_LIDER','AVISO_TEMPO','PRORROGACAO','ENCERRAMENTO','SISTEMA') NOT NULL DEFAULT 'SISTEMA',
  nm_autor    VARCHAR(60)  NOT NULL DEFAULT 'Pregoeiro Eletrônico (Sistema)',
  ds_mensagem VARCHAR(500) NOT NULL,
  dh_mensagem DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id_mensagem),
  KEY ix_disputas_mensagens_sala_data (id_sala, id_mensagem DESC),
  CONSTRAINT fk_disputas_mensagens_salas FOREIGN KEY (id_sala) REFERENCES tb_disputas_salas (id_sala) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
