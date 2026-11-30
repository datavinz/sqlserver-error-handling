/* ================================================================================
   Scopo        : Procedura di esempio: errore di esecuzione (inserimento di NULL in una colonna NOT NULL) gestito dal modello
   Database     : quello selezionato da chi esegue lo script (nessun database dedicato, nessun USE)
   Prerequisiti : install/10_tabelle.sql; Database Mail, se si usa @InvioMail = 1 (invio commentato: la mail viene stampata con PRINT)
   Effetti      : Crea o modifica la procedura Insert_Data_1
   ================================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE Insert_Data_1 
@P_a INT, @P_b INT, @InvioMail INT = 0  		
AS
  SET XACT_ABORT, NOCOUNT ON  
  BEGIN 
    BEGIN TRY 
        BEGIN TRANSACTION  

			 -- [1] MODALITÀ OBJECT_ID PER UNA SOLA TABELLA
             IF OBJECT_ID('dbo.Tabella_test', 'U') IS NOT NULL  
				 BEGIN
						INSERT Tabella_test(a, b) VALUES (@P_a, @P_b)
				 END  
             ELSE  
			 BEGIN   
				RAISERROR('Tabella_test non trovata.', 16, 1);  
			 END  
			  
        COMMIT TRANSACTION 
    END TRY  
  
    BEGIN CATCH  
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;  

        -- Estrazione e compilazione informazioni dell'errore  
        DECLARE  
            @ErrMsg    NVARCHAR(4000) = ERROR_MESSAGE(),  
            @ErrSev    INT           = ERROR_SEVERITY(),  
            @ErrState  INT           = ERROR_STATE(),  
            @ErrNr     INT           = ERROR_NUMBER(),  
            @ErrProc   SYSNAME       = ERROR_PROCEDURE(),  
            @ErrLine   INT           = ERROR_LINE();  

        IF @ErrMsg NOT LIKE '*%'  
            BEGIN  
                SELECT  
                    @ErrMsg = '* ' + COALESCE(QUOTENAME(@ErrProc), '<dynamic SQL>')  
                    + ', Line ' + LTRIM(STR(@ErrLine))  
                    + '. Error_nr. ' + LTRIM(STR(@ErrNr))  
                    + ': ' + @ErrMsg;  
            END  

        IF @InvioMail = 1  
            BEGIN   -- Settare tutti quelli segnalati con '*'
				DECLARE 
					@NomeScriptProc		NVARCHAR(100) = 'Insert_Data',			  -- * SETTARE
					@P_Subject			NVARCHAR(255) = 'FAILED: Job TEST_ETL',   -- * SETTARE 
                    @Istanza            NVARCHAR(50)  = 'XXX.XXX.XX.XXX',         -- * SETTARE
                    @Passaggio          NVARCHAR(50)  = 'Exec_Insert_Data_1',     -- * SETTARE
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


				PRINT @P_Body
				/*
				EXEC msdb.dbo.sp_send_dbmail
					@profile_name	= '{{PROFILO_MAIL}}',				/* Profilo Mail */			
					@recipients		= '{{EMAIL_UTENTE}}', 			/* Destinatario*/
					@body			= @P_Body,					/* Testo */		
					@subject		= @P_Subject;				/* Oggetto */
				*/
			END  	  		
        ;THROW  
    END CATCH;  
END  
GO
