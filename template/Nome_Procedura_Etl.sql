/* ================================================================================
   Scopo        : Modello di stored procedure con gestione degli errori (TRY/CATCH, XACT_ABORT, THROW) e mail di errore opzionale. Da copiare e adattare: non e' un oggetto della soluzione.
   Database     : quello della procedura che si sviluppa
   Prerequisiti : Database Mail configurato, se si usa @InvioMail = 1
   Effetti      : Crea o modifica la procedura Nome_Procedura_Etl
   ================================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- ========================================================================================================================
-- TEMPLATE STANDARD_ERROR_HANDLING
-- ========================================================================================================================
	/* In caso di esecuzione manuale commentare "CREATE PROCEDURE AS" e decommentare l'istruzione "DECLARE @InvioMail..."
       il Parametro Mail serve solo nel caso nel blocco di codice ci sia una sottoprocedura con a sua volta un 
	   error_mail_handling, quindi onde evitare mail ridondanti si preferisce rilanciare solo la mail della sottoprocedura.
	*/
-- ========================================================================================================================

CREATE OR ALTER PROCEDURE Nome_Procedura_Etl 
		 @InvioMail INT = 0  -- Parametro per invio email (default: 0 - disattivato)
		-- ,@Parametro_1 VARCHAR(50) NULL, @Parametro_2 VARCHAR(50) NULL -- Parametri Eventuali 
AS
  SET XACT_ABORT, NOCOUNT ON  
  BEGIN 

	-- DECLARE @InvioMail INT = 0  
	-- ===================================================================================================================
    -- SEZIONE TRY: Esegue il codice principale con gestione transazioni  
    BEGIN TRY 
        -- Attivazione TRANSACTION
        BEGIN TRANSACTION  

			-- =========================================================================================== 
            -- Compilare il controllo degli errori di compilazione con gli oggetti presenti nello script:  
			 IF EXISTS  (SELECT 1 
			             FROM dbEXAMPLE1.sys.tables t 
						 INNER JOIN dbEXAMPLE1.sys.schemas s 
						 ON t.schema_id = s.schema_id 
						 WHERE t.name = 'TAB1' AND s.name = 'dbo')

			 AND EXISTS (SELECT 1 
			             FROM dbEXAMPLE2.sys.views v 
						 INNER JOIN dbEXAMPLE2.sys.schemas s 
						 ON v.schema_id = s.schema_id 
						 WHERE v.name = 'TAB2' AND s.name = 'dbo')

				 BEGIN
						-- Blocco di Codice In Line o Procedura
						SELECT 1
						-- Exec
				 END  
             ELSE  
			 BEGIN  
				-- Questo eviterà l’errore di compilazione se la tabella/e non esiste  
				RAISERROR('OBJECT inesistente..', 16, 1);  
			 END  		 
			-- ===========================================================================================
       
        -- Commit finale se la procedura usa transazioni  
        COMMIT TRANSACTION;  
    END TRY  

    -- SEZIONE CATCH: Gestione dell'errore  
    BEGIN CATCH  
        -- Se c’è un errore, rollback della transazione (se aperta)
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;  

        -- Estrazione informazioni dell'errore  
        DECLARE  
            @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE(), @ErrSev INT = ERROR_SEVERITY(), @ErrState INT = ERROR_STATE(),  
            @ErrNr INT = ERROR_NUMBER(),  @ErrProc SYSNAME = ERROR_PROCEDURE(), @ErrLine INT = ERROR_LINE();  

        -- Compilazione messaggio di errore dettagliato  
        IF @ErrMsg NOT LIKE '*%'  
            BEGIN  
                SELECT  
                    @ErrMsg = '* ' + COALESCE(QUOTENAME(@ErrProc), '<dynamic SQL>') + ', Line ' + LTRIM(STR(@ErrLine))  
                    + '. Error_nr. ' + LTRIM(STR(@ErrNr)) + ': ' + @ErrMsg;  
            END  

        -- Invio email solo se il parametro è impostato a 1
        IF @InvioMail = 1  
            BEGIN -- SETTARE TUTTI QUELLI SEGNALATI CON '*' 
				DECLARE 
					@NomeScriptProc		NVARCHAR(100) = 'Procedura | ETL',				-- * SETTARE
					@P_Subject			NVARCHAR(255) = 'FAILED: JOB XXXXX',			-- * SETTARE 
                    @Istanza            NVARCHAR(50)  = 'XXX.XXX.XX.XXX',               -- * SETTARE
                    @Passaggio          NVARCHAR(50)  = 'XXXXX',			            -- * SETTARE
                    @DT					NVARCHAR(50)  = CONVERT(NVARCHAR, GETDATE(), 120),	
					@P_Body				NVARCHAR(MAX);

				SET @P_Subject = @P_Subject + ' ' + @Istanza
				SET @P_Body = 
					  'Riscontrato un errore nel processo.' + CHAR(13) + CHAR(10) + CHAR(13) + CHAR(10) 
					+ 'Nome Object: ' + @NomeScriptProc		+ CHAR(13) + CHAR(10) + CHAR(13) + CHAR(10) 
					+ 'Data e Ora dell''Errore: ' + @DT		+ CHAR(13) + CHAR(10) + CHAR(13) + CHAR(10) 
					+ 'Passaggio Job: '	+ @Passaggio    	+ CHAR(13) + CHAR(10) + CHAR(13) + CHAR(10) 
					+ 'Istanza: ' + @Istanza				+ CHAR(13) + CHAR(10) + CHAR(13) + CHAR(10) 
					+ @errmsg 
	
				-- Invio email
				EXEC msdb.dbo.sp_send_dbmail
					@profile_name	= '{{PROFILO_MAIL}}',										    /* Profilo Mail */			
					@recipients		= '{{EMAIL_UTENTE}}',										/* Destinatario*/
					@body			= @P_Body,												/* Testo */		
					@subject		= @P_Subject;											/* Oggetto */
			END  	  		
        ;THROW  
    END CATCH;  
END  
GO
