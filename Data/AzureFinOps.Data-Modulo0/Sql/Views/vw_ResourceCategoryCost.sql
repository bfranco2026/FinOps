-- View: cost.vw_ResourceCategoryCost
-- Centralized classification for Module 4 resource dashboards.
-- Maps raw FOCUS cost rows into business-friendly resource categories,
-- network/app subcategories, and cost nature buckets.
-- Executed via dynamic SQL so CREATE OR ALTER survives EF idempotent scripts.
EXEC(N'
CREATE OR ALTER VIEW cost.vw_ResourceCategoryCost AS
SELECT
    cf.CostFactId,
    cf.ChargePeriodStart,
    cf.ChargePeriodEnd,
    cf.BillingPeriod,
    cf.SubscriptionId,
    cf.SubscriptionName,
    cf.BillingCurrency,
    cf.ResourceGroup,
    cf.ResourceId,
    cf.ResourceName,
    cf.ResourceType,
    cf.ServiceCategory,
    cf.ServiceName,
    cf.ChargeDescription,
    cf.BilledCost,
    cf.EffectiveCost,
    cf.Tag_Application,
    cf.Tag_CostCenter,
    cf.Tag_Environment,
    cf.Tag_Owner,
    CASE
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''Application''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Application''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''Application''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''VirtualMachine''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SqlServer''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''SqlServer''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SqlServer''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Backup''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Backup''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Storage''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/%'' THEN ''Network''
        WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
        WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''virtual machines licenses'') THEN ''VirtualMachine''
        WHEN norm.ServiceCategoryNormalized = ''sql database'' THEN ''SqlServer''
        WHEN norm.ServiceCategoryNormalized = ''azure app service'' THEN ''Application''
        WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network''
        WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
        ELSE ''Other''
    END AS CategoryCode,
    CASE
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''Application''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Application''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''Application''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''Virtual machines''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SQL servers''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''SQL servers''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SQL servers''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Backup''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Backup''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Storage''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/%'' THEN ''Network''
        WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
        WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''virtual machines licenses'') THEN ''Virtual machines''
        WHEN norm.ServiceCategoryNormalized = ''sql database'' THEN ''SQL servers''
        WHEN norm.ServiceCategoryNormalized = ''azure app service'' THEN ''Application''
        WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network''
        WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
        ELSE ''Other''
    END AS CategoryLabel,
    CASE
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''DeploymentSlot''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''WebApp''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''AppServicePlan''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/bastionhosts%'' THEN ''Bastion''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoorwebapplicationfirewallpolicies%'' THEN ''FrontDoorWafPolicy''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoors%'' THEN ''FrontDoor''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkwatchers%'' THEN ''NetworkWatcher''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privateendpoints%'' THEN ''PrivateEndpoint''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/publicipaddresses%'' THEN ''PublicIpAddress''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privatednszones%'' THEN ''PrivateDnsZone''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/applicationgateways%'' THEN ''ApplicationGateway''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/loadbalancers%'' THEN ''LoadBalancer''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkinterfaces%'' THEN ''NetworkInterface''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/virtualnetworks%'' THEN ''VirtualNetwork''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SqlDatabase''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''ManagedInstance''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SqlServer''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''RecoveryServicesVault''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''BackupVault''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''RestorePointCollection''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''StorageAccount''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''ManagedDisk''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''VirtualMachine''
        WHEN norm.ServiceNameNormalized LIKE ''%front door%'' THEN ''FrontDoor''
        WHEN norm.ServiceNameNormalized LIKE ''%bastion%'' THEN ''Bastion''
        WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''AppService''
        WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
        WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
        WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''NetworkService''
        ELSE ''Other''
    END AS SubcategoryCode,
    CASE
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''App Service deployment slot''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Web app''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''App Service plan''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/bastionhosts%'' THEN ''Bastion''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoorwebapplicationfirewallpolicies%'' THEN ''Front Door WAF policy''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoors%'' THEN ''Front Door''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkwatchers%'' THEN ''Network watcher''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privateendpoints%'' THEN ''Private endpoint''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/publicipaddresses%'' THEN ''Public IP address''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privatednszones%'' THEN ''Private DNS zone''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/applicationgateways%'' THEN ''Application gateway''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/loadbalancers%'' THEN ''Load balancer''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkinterfaces%'' THEN ''Network interface''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/virtualnetworks%'' THEN ''Virtual network''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SQL database''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''Managed instance''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SQL server''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Recovery Services vault''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup vault''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Restore point collection''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage account''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Managed disk''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''Virtual machine''
        WHEN norm.ServiceNameNormalized LIKE ''%front door%'' THEN ''Front Door''
        WHEN norm.ServiceNameNormalized LIKE ''%bastion%'' THEN ''Bastion''
        WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''App Service''
        WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup service''
        WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage service''
        WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network service''
        ELSE ''Other''
    END AS SubcategoryLabel,
    CASE
        WHEN norm.ServiceCategoryNormalized = ''backup''
            OR norm.ChargeDescriptionNormalized LIKE ''%protected instance%''
            OR norm.ChargeDescriptionNormalized LIKE ''%pitr backup%''
            OR norm.ChargeDescriptionNormalized LIKE ''%archive%''
            THEN ''Backup''
        WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'')
            OR norm.ChargeDescriptionNormalized LIKE ''%data transfer%''
            OR norm.ChargeDescriptionNormalized LIKE ''%ingress%''
            OR norm.ChargeDescriptionNormalized LIKE ''%egress%''
            THEN ''Network''
        WHEN norm.ServiceCategoryNormalized = ''storage''
            OR norm.ChargeDescriptionNormalized LIKE ''%data stored%''
            OR norm.ChargeDescriptionNormalized LIKE ''%disk%''
            OR norm.ChargeDescriptionNormalized LIKE ''%snapshot%''
            OR norm.ChargeDescriptionNormalized LIKE ''%operations%''
            OR norm.ChargeDescriptionNormalized LIKE ''%io%''
            THEN ''Storage''
        WHEN norm.ServiceCategoryNormalized IN (''virtual machines licenses'', ''microsoft defender for cloud'')
            OR norm.ServiceNameNormalized LIKE ''%license%''
            OR norm.ServiceNameNormalized LIKE ''%defender%''
            THEN ''License''
        WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''sql database'', ''azure app service'')
            THEN ''Compute''
        ELSE ''Other''
    END AS CostNatureCode,
    CASE
        WHEN norm.ServiceCategoryNormalized = ''backup''
            OR norm.ChargeDescriptionNormalized LIKE ''%protected instance%''
            OR norm.ChargeDescriptionNormalized LIKE ''%pitr backup%''
            OR norm.ChargeDescriptionNormalized LIKE ''%archive%''
            THEN ''Backup''
        WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'')
            OR norm.ChargeDescriptionNormalized LIKE ''%data transfer%''
            OR norm.ChargeDescriptionNormalized LIKE ''%ingress%''
            OR norm.ChargeDescriptionNormalized LIKE ''%egress%''
            THEN ''Network''
        WHEN norm.ServiceCategoryNormalized = ''storage''
            OR norm.ChargeDescriptionNormalized LIKE ''%data stored%''
            OR norm.ChargeDescriptionNormalized LIKE ''%disk%''
            OR norm.ChargeDescriptionNormalized LIKE ''%snapshot%''
            OR norm.ChargeDescriptionNormalized LIKE ''%operations%''
            OR norm.ChargeDescriptionNormalized LIKE ''%io%''
            THEN ''Storage''
        WHEN norm.ServiceCategoryNormalized IN (''virtual machines licenses'', ''microsoft defender for cloud'')
            OR norm.ServiceNameNormalized LIKE ''%license%''
            OR norm.ServiceNameNormalized LIKE ''%defender%''
            THEN ''License''
        WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''sql database'', ''azure app service'')
            THEN ''Compute''
        ELSE ''Other''
    END AS CostNatureLabel
FROM cost.CostFact AS cf
CROSS APPLY (
    SELECT
        LOWER(ISNULL(cf.ResourceType, N'''')) AS ResourceTypeNormalized,
        LOWER(ISNULL(cf.ServiceCategory, N'''')) AS ServiceCategoryNormalized,
        LOWER(ISNULL(cf.ServiceName, N'''')) AS ServiceNameNormalized,
        LOWER(ISNULL(cf.ChargeDescription, N'''')) AS ChargeDescriptionNormalized
) AS norm;
');