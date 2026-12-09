using licithub_api_usuarios.Models;
using Microsoft.EntityFrameworkCore;

namespace licithub_api_usuarios.Data;

/// <summary>
/// Contexto isolado conectado exclusivamente ao banco `db_licitacoes_cofre`.
/// Não compartilha tabelas nem Foreign Keys com o banco operacional `db_licitacoes`.
/// </summary>
public sealed class ContextoCofre(DbContextOptions<ContextoCofre> options) : DbContext(options)
{
    public DbSet<CofreEmpresa> EmpresasCofre => Set<CofreEmpresa>();
    public DbSet<CofreConsentimento> Consentimentos => Set<CofreConsentimento>();
    public DbSet<CofreAuditoria> Auditorias => Set<CofreAuditoria>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<CofreEmpresa>(entity =>
        {
            entity.ToTable("tb_cofre_empresas");
            entity.HasKey(e => e.Id);
            entity.Property(e => e.Id).HasColumnName("id_cofre");
            entity.Property(e => e.CofreUuid).HasColumnName("cd_cofre_uuid").HasMaxLength(36).HasConversion<Guid>().IsRequired();
            entity.Property(e => e.HashCnpjBlind).HasColumnName("hs_cnpj_blind").HasMaxLength(64).IsRequired();
            entity.Property(e => e.HashCpfResponsavelBlind).HasColumnName("hs_cpf_responsavel_blind").HasMaxLength(64);
            entity.Property(e => e.DadosIdentificacaoCifrados).HasColumnName("ct_dados_identificacao").IsRequired();
            entity.Property(e => e.DadosResponsavelCifrados).HasColumnName("ct_dados_responsavel").IsRequired();
            entity.Property(e => e.DadosEstrategicosCifrados).HasColumnName("ct_dados_estrategicos").IsRequired();
            entity.Property(e => e.VersaoChave).HasColumnName("nr_versao_chave");
            entity.Property(e => e.OnboardingConcluido).HasColumnName("fl_onboarding_concluido");
            entity.Property(e => e.Anonimizado).HasColumnName("fl_anonimizado");
            entity.Property(e => e.DataCriacao).HasColumnName("dh_criacao");
            entity.Property(e => e.DataAtualizacao).HasColumnName("dh_atualizacao");
            entity.Property(e => e.DataAnonimizacao).HasColumnName("dh_anonimizacao");
            entity.HasIndex(e => e.CofreUuid).IsUnique();
            entity.HasIndex(e => e.HashCnpjBlind).IsUnique();
        });

        modelBuilder.Entity<CofreConsentimento>(entity =>
        {
            entity.ToTable("tb_cofre_consentimentos");
            entity.HasKey(e => e.Id);
            entity.Property(e => e.Id).HasColumnName("id_consentimento");
            entity.Property(e => e.CofreUuid).HasColumnName("cd_cofre_uuid").HasMaxLength(36).HasConversion<Guid>().IsRequired();
            entity.Property(e => e.Finalidade).HasColumnName("tp_finalidade").HasMaxLength(40).IsRequired();
            entity.Property(e => e.VersaoTermo).HasColumnName("vs_termo").HasMaxLength(30).IsRequired();
            entity.Property(e => e.HashTextoTermo).HasColumnName("hs_texto_termo").HasMaxLength(64).IsRequired();
            entity.Property(e => e.NomeAssinante).HasColumnName("nm_assinante").HasMaxLength(150);
            entity.Property(e => e.Concedido).HasColumnName("fl_concedido");
            entity.Property(e => e.IpMascarado).HasColumnName("ds_ip_mascarado").HasMaxLength(45);
            entity.Property(e => e.HashIpOrigem).HasColumnName("hs_ip_origem").HasMaxLength(64);
            entity.Property(e => e.UserAgent).HasColumnName("ds_user_agent").HasMaxLength(255);
            entity.Property(e => e.DataRegistro).HasColumnName("dh_registro");
            entity.Property(e => e.DataRevogacao).HasColumnName("dh_revogacao");
        });

        modelBuilder.Entity<CofreAuditoria>(entity =>
        {
            entity.ToTable("tb_cofre_auditoria");
            entity.HasKey(e => e.Id);
            entity.Property(e => e.Id).HasColumnName("id_auditoria");
            entity.Property(e => e.CofreUuid).HasColumnName("cd_cofre_uuid").HasMaxLength(36).HasConversion<Guid>().IsRequired();
            entity.Property(e => e.IdUsuarioAtor).HasColumnName("id_usuario_ator");
            entity.Property(e => e.Operacao).HasColumnName("tp_operacao").HasMaxLength(45).IsRequired();
            entity.Property(e => e.Detalhe).HasColumnName("ds_detalhe").HasMaxLength(300);
            entity.Property(e => e.HashIpOrigem).HasColumnName("hs_ip_origem").HasMaxLength(64);
            entity.Property(e => e.UserAgent).HasColumnName("ds_user_agent").HasMaxLength(255);
            entity.Property(e => e.DataOcorrencia).HasColumnName("dh_ocorrencia");
        });
    }
}
