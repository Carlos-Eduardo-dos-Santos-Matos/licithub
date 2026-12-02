-- =====================================================================
-- 04_schema_robo_lances.sql — MySQL 8.0.16+
-- ---------------------------------------------------------------------
-- FASE B: ROBÔ AUTOMÁTICO DE LANCES (PESOS, CONTRAPESOS E AUDITORIA)
-- Princípios de segurança e conformidade (Lei nº 14.133/2021):
--   • Isolamento estrito por (id_sala, id_empresa): o robô de uma empresa
--     JAMAIS acessa o piso mínimo (stop-loss) ou estratégia de outra empresa.
--   • Trilha de auditoria transparente de cada decisão, bloqueio ou Kill Switch.
-- =====================================================================

USE db_licitacoes;

CREATE TABLE IF NOT EXISTS tb_robo_configuracoes (
  id_robo_config             BIGINT        NOT NULL AUTO_INCREMENT,
  id_sala                    BIGINT        NOT NULL,
  id_empresa                 BIGINT        NOT NULL,
  id_usuario_configurador    BIGINT        NULL,
  fl_ativo                   TINYINT(1)    NOT NULL DEFAULT 0,
  fl_kill_switch             TINYINT(1)    NOT NULL DEFAULT 0 COMMENT '1 = parada de emergência acionada',
  tp_modo_execucao           VARCHAR(20)   NOT NULL DEFAULT 'AUTOMATICO' COMMENT 'AUTOMATICO | ASSISTIDO',
  tp_estrategia              VARCHAR(20)   NOT NULL DEFAULT 'EQUILIBRADA' COMMENT 'AGRESSIVA | EQUILIBRADA | CONSERVADORA',
  vl_piso_minimo             DECIMAL(15,2) NOT NULL COMMENT 'Stop-loss absoluto inegociável da empresa',
  tp_degrau                  VARCHAR(25)   NOT NULL DEFAULT 'INTERVALO_EDITAL' COMMENT 'INTERVALO_EDITAL | FIXO | PERCENTUAL',
  vl_degrau                  DECIMAL(15,2) NOT NULL DEFAULT 0.00,
  nr_cooldown_s              INT           NOT NULL DEFAULT 4,
  pc_limite_queda_unica      DECIMAL(6,2)  NOT NULL DEFAULT 5.00 COMMENT 'Circuit breaker contra queda anômala (%)',
  nr_max_lances              INT           NOT NULL DEFAULT 30,
  qt_lances_enviados         INT           NOT NULL DEFAULT 0,
  vl_lance_sugerido_pendente DECIMAL(15,2) NULL,
  ds_motivo_sugestao         VARCHAR(350)  NULL,
  st_ultimo_status           VARCHAR(40)   NOT NULL DEFAULT 'PAUSADO',
  nr_ultimo_score            INT           NOT NULL DEFAULT 0,
  dh_ultimo_lance_robo       DATETIME      NULL,
  dh_ultima_avaliacao        DATETIME      NULL,
  dh_atualizacao             DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id_robo_config),
  UNIQUE KEY uq_robo_sala_empresa (id_sala, id_empresa),
  KEY ix_robo_ativo_sala (fl_ativo, fl_kill_switch, id_sala),
  CONSTRAINT fk_robo_cfg_salas    FOREIGN KEY (id_sala)    REFERENCES tb_disputas_salas (id_sala) ON DELETE CASCADE,
  CONSTRAINT fk_robo_cfg_empresas FOREIGN KEY (id_empresa) REFERENCES tb_empresas (id_empresa)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS tb_robo_auditoria (
  id_robo_auditoria    BIGINT        NOT NULL AUTO_INCREMENT,
  id_sala              BIGINT        NOT NULL,
  id_empresa           BIGINT        NOT NULL,
  tp_decisao           VARCHAR(40)   NOT NULL COMMENT 'LANCE_ENVIADO | SUGESTAO_ASSISTIDA | BLOQUEADO_PISO_MINIMO | BLOQUEADO_QUEDA_BRUSCA | BLOQUEADO_LIMITE_LANCES | KILL_SWITCH_ACIONADO | CONFIGURACAO_ATUALIZADA',
  vl_menor_lance_sala  DECIMAL(15,2) NOT NULL,
  vl_lance_calculado   DECIMAL(15,2) NULL,
  vl_piso_configurado  DECIMAL(15,2) NOT NULL,
  nr_score_ponderado   INT           NOT NULL DEFAULT 0,
  ds_justificativa     VARCHAR(400)  NOT NULL,
  dh_ocorrencia        DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id_robo_auditoria),
  KEY ix_robo_auditoria_sala_emp (id_sala, id_empresa, id_robo_auditoria DESC),
  CONSTRAINT fk_robo_aud_salas    FOREIGN KEY (id_sala)    REFERENCES tb_disputas_salas (id_sala) ON DELETE CASCADE,
  CONSTRAINT fk_robo_aud_empresas FOREIGN KEY (id_empresa) REFERENCES tb_empresas (id_empresa)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
