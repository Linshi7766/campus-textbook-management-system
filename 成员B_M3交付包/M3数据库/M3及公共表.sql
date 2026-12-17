/*==============================================================*/
/* M3 及公共表（物理数据模型 M3数据库表模型.pdm）               */
/* DBMS: Microsoft SQL Server 2012                             */
/* Tables: SysUser / Seller / OrderSummary / SummaryDetail /    */
/*         PurchaseOrder / OrderDetail / SellerEvaluation      */
/*==============================================================*/


if exists (select 1
            from  sysindexes
           where  id    = object_id('SysUser')
            and   name  = 'IX_SysUser_role'
            and   indid > 0
            and   indid < 255)
   drop index SysUser.IX_SysUser_role
go

if exists (select 1
            from  sysindexes
           where  id    = object_id('SysUser')
            and   name  = 'UQ_SysUser_account'
            and   indid > 0
            and   indid < 255)
   drop index SysUser.UQ_SysUser_account
go

if exists (select 1
            from  sysobjects
           where  id = object_id('SysUser')
            and   type = 'U')
   drop table SysUser
go

/*==============================================================*/
/* Table: SysUser                                               */
/*==============================================================*/
create table SysUser (
   userId               int                  identity,
   account              nvarchar(50)         not null,
   password             nvarchar(100)        not null,
   role                 nvarchar(20)         not null,
   realName             nvarchar(50)         not null,
   status               nvarchar(10)         not null default '启用',
   constraint PK_SYSUSER primary key (userId),
   constraint CK_SysUser_role_status check (role IN (N'任课教师',N'教研室主任',N'教材管理员',N'学生',N'书商') AND status IN (N'启用',N'停用'))
)
go

if exists (select 1 from  sys.extended_properties
           where major_id = object_id('SysUser') and minor_id = 0)
begin 
   declare @CurrentUser sysname 
select @CurrentUser = user_name() 
execute sp_dropextendedproperty 'MS_Description',  
   'user', @CurrentUser, 'table', 'SysUser' 
 
end 


select @CurrentUser = user_name() 
execute sp_addextendedproperty 'MS_Description',  
   '系统用户表（公共表）', 
   'user', @CurrentUser, 'table', 'SysUser'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('SysUser')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'userId')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'SysUser', 'column', 'userId'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '自增主键',
   'user', @CurrentUser, 'table', 'SysUser', 'column', 'userId'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('SysUser')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'account')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'SysUser', 'column', 'account'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '登录账号（工号/学号/书商编码）',
   'user', @CurrentUser, 'table', 'SysUser', 'column', 'account'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('SysUser')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'password')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'SysUser', 'column', 'password'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   'BCrypt/SHA-256 摘要，不存明文',
   'user', @CurrentUser, 'table', 'SysUser', 'column', 'password'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('SysUser')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'role')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'SysUser', 'column', 'role'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '任课教师/教研室主任/教材管理员/学生/书商',
   'user', @CurrentUser, 'table', 'SysUser', 'column', 'role'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('SysUser')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'realName')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'SysUser', 'column', 'realName'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '真实姓名',
   'user', @CurrentUser, 'table', 'SysUser', 'column', 'realName'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('SysUser')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'status')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'SysUser', 'column', 'status'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '启用/停用，停用禁止登录',
   'user', @CurrentUser, 'table', 'SysUser', 'column', 'status'
go

/*==============================================================*/
/* Index: UQ_SysUser_account                                    */
/*==============================================================*/
create unique index UQ_SysUser_account on SysUser (
account ASC
)
go

/*==============================================================*/
/* Index: IX_SysUser_role                                       */
/*==============================================================*/
create index IX_SysUser_role on SysUser (
role ASC
)
go

if exists (select 1
            from  sysindexes
           where  id    = object_id('Seller')
            and   name  = 'UQ_Seller_sellerCode'
            and   indid > 0
            and   indid < 255)
   drop index Seller.UQ_Seller_sellerCode
go

if exists (select 1
            from  sysobjects
           where  id = object_id('Seller')
            and   type = 'U')
   drop table Seller
go

/*==============================================================*/
/* Table: Seller                                                */
/*==============================================================*/
create table Seller (
   sellerId             int                  identity,
   sellerCode           nvarchar(20)         not null,
   sellerName           nvarchar(100)        not null,
   contactPerson        nvarchar(50)         null,
   phone                nvarchar(20)         null,
   address              nvarchar(200)        null,
   status               nvarchar(10)         not null default '启用',
   createTime           datetime             not null default getdate(),
   constraint PK_SELLER primary key (sellerId),
   constraint CK_Seller_status check (status IN (N'启用',N'停用'))
)
go

if exists (select 1 from  sys.extended_properties
           where major_id = object_id('Seller') and minor_id = 0)
begin 
   declare @CurrentUser sysname 
select @CurrentUser = user_name() 
execute sp_dropextendedproperty 'MS_Description',  
   'user', @CurrentUser, 'table', 'Seller' 
 
end 


select @CurrentUser = user_name() 
execute sp_addextendedproperty 'MS_Description',  
   '书商表（M3）', 
   'user', @CurrentUser, 'table', 'Seller'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('Seller')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'sellerId')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'Seller', 'column', 'sellerId'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '自增主键',
   'user', @CurrentUser, 'table', 'Seller', 'column', 'sellerId'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('Seller')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'status')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'Seller', 'column', 'status'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '启用/停用',
   'user', @CurrentUser, 'table', 'Seller', 'column', 'status'
go

/*==============================================================*/
/* Index: UQ_Seller_sellerCode                                  */
/*==============================================================*/
create unique index UQ_Seller_sellerCode on Seller (
sellerCode ASC
)
go

if exists (select 1
            from  sysindexes
           where  id    = object_id('OrderSummary')
            and   name  = 'UQ_OrderSummary_summaryNo'
            and   indid > 0
            and   indid < 255)
   drop index OrderSummary.UQ_OrderSummary_summaryNo
go

if exists (select 1
            from  sysobjects
           where  id = object_id('OrderSummary')
            and   type = 'U')
   drop table OrderSummary
go

/*==============================================================*/
/* Table: OrderSummary                                          */
/*==============================================================*/
create table OrderSummary (
   summaryId            int                  identity,
   summaryNo            nvarchar(30)         not null,
   semester             nvarchar(20)         not null,
   totalCount           int                  not null default 0,
   totalAmount          decimal(10,2)        not null default 0,
   status               nvarchar(20)         not null default '待汇总',
   statTime             datetime             null,
   createTime           datetime             not null default getdate(),
   remark               nvarchar(200)        null,
   constraint PK_ORDERSUMMARY primary key (summaryId),
   constraint CK_OrderSummary_status_amount check (totalCount >= 0 AND totalAmount >= 0 AND status IN (N'待汇总',N'已汇总',N'已拆分',N'已完成',N'已取消'))
)
go

if exists (select 1 from  sys.extended_properties
           where major_id = object_id('OrderSummary') and minor_id = 0)
begin 
   declare @CurrentUser sysname 
select @CurrentUser = user_name() 
execute sp_dropextendedproperty 'MS_Description',  
   'user', @CurrentUser, 'table', 'OrderSummary' 
 
end 


select @CurrentUser = user_name() 
execute sp_addextendedproperty 'MS_Description',  
   '订购汇总单（M3）', 
   'user', @CurrentUser, 'table', 'OrderSummary'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('OrderSummary')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'summaryId')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'OrderSummary', 'column', 'summaryId'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '自增主键',
   'user', @CurrentUser, 'table', 'OrderSummary', 'column', 'summaryId'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('OrderSummary')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'summaryNo')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'OrderSummary', 'column', 'summaryNo'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   'HZ+学期+流水',
   'user', @CurrentUser, 'table', 'OrderSummary', 'column', 'summaryNo'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('OrderSummary')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'semester')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'OrderSummary', 'column', 'semester'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '如 2026-2027-1',
   'user', @CurrentUser, 'table', 'OrderSummary', 'column', 'semester'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('OrderSummary')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'totalCount')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'OrderSummary', 'column', 'totalCount'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '订数合计',
   'user', @CurrentUser, 'table', 'OrderSummary', 'column', 'totalCount'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('OrderSummary')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'status')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'OrderSummary', 'column', 'status'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '待汇总/已汇总/已拆分/已完成/已取消',
   'user', @CurrentUser, 'table', 'OrderSummary', 'column', 'status'
go

/*==============================================================*/
/* Index: UQ_OrderSummary_summaryNo                             */
/*==============================================================*/
create unique index UQ_OrderSummary_summaryNo on OrderSummary (
summaryNo ASC
)
go

if exists (select 1
   from sys.sysreferences r join sys.sysobjects o on (o.id = r.constid and o.type = 'F')
   where r.fkeyid = object_id('SummaryDetail') and o.name = 'FK_SummaryDetail_OrderSummary')
alter table SummaryDetail
   drop constraint FK_SummaryDetail_OrderSummary
go

if exists (select 1
            from  sysindexes
           where  id    = object_id('SummaryDetail')
            and   name  = 'UQ_SummaryDetail_summary_textbook'
            and   indid > 0
            and   indid < 255)
   drop index SummaryDetail.UQ_SummaryDetail_summary_textbook
go

if exists (select 1
            from  sysobjects
           where  id = object_id('SummaryDetail')
            and   type = 'U')
   drop table SummaryDetail
go

/*==============================================================*/
/* Table: SummaryDetail                                         */
/*==============================================================*/
create table SummaryDetail (
   detailId             int                  identity,
   summaryId            int                  not null,
   textbookId           int                  not null,
   isbn                 nvarchar(20)         not null,
   textbookName         nvarchar(100)        not null,
   publisher            nvarchar(100)        null,
   price                decimal(10,2)        not null default 0,
   summaryCount         int                  not null default 0,
   lockedCount          int                  not null default 0,
   remark               nvarchar(200)        null,
   constraint PK_SUMMARYDETAIL primary key (detailId),
   constraint CK_SummaryDetail_count check (summaryCount >= 0 AND lockedCount >= 0)
)
go

if exists (select 1 from  sys.extended_properties
           where major_id = object_id('SummaryDetail') and minor_id = 0)
begin 
   declare @CurrentUser sysname 
select @CurrentUser = user_name() 
execute sp_dropextendedproperty 'MS_Description',  
   'user', @CurrentUser, 'table', 'SummaryDetail' 
 
end 


select @CurrentUser = user_name() 
execute sp_addextendedproperty 'MS_Description',  
   '汇总明细（M3）', 
   'user', @CurrentUser, 'table', 'SummaryDetail'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('SummaryDetail')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'detailId')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'SummaryDetail', 'column', 'detailId'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '自增主键',
   'user', @CurrentUser, 'table', 'SummaryDetail', 'column', 'detailId'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('SummaryDetail')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'summaryId')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'SummaryDetail', 'column', 'summaryId'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   'FK -> OrderSummary.summaryId',
   'user', @CurrentUser, 'table', 'SummaryDetail', 'column', 'summaryId'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('SummaryDetail')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'textbookId')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'SummaryDetail', 'column', 'textbookId'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '教材表属M1，任务15并表后补FK',
   'user', @CurrentUser, 'table', 'SummaryDetail', 'column', 'textbookId'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('SummaryDetail')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'summaryCount')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'SummaryDetail', 'column', 'summaryCount'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '订数',
   'user', @CurrentUser, 'table', 'SummaryDetail', 'column', 'summaryCount'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('SummaryDetail')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'lockedCount')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'SummaryDetail', 'column', 'lockedCount'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '库存抵扣/下单占用',
   'user', @CurrentUser, 'table', 'SummaryDetail', 'column', 'lockedCount'
go

/*==============================================================*/
/* Index: UQ_SummaryDetail_summary_textbook                     */
/*==============================================================*/
create unique index UQ_SummaryDetail_summary_textbook on SummaryDetail (
summaryId ASC,
textbookId ASC
)
go

alter table SummaryDetail
   add constraint FK_SummaryDetail_OrderSummary foreign key (summaryId)
      references OrderSummary (summaryId)
go

if exists (select 1
   from sys.sysreferences r join sys.sysobjects o on (o.id = r.constid and o.type = 'F')
   where r.fkeyid = object_id('PurchaseOrder') and o.name = 'FK_PurchaseOrder_OrderSummary')
alter table PurchaseOrder
   drop constraint FK_PurchaseOrder_OrderSummary
go

if exists (select 1
   from sys.sysreferences r join sys.sysobjects o on (o.id = r.constid and o.type = 'F')
   where r.fkeyid = object_id('PurchaseOrder') and o.name = 'FK_PurchaseOrder_Seller')
alter table PurchaseOrder
   drop constraint FK_PurchaseOrder_Seller
go

if exists (select 1
            from  sysindexes
           where  id    = object_id('PurchaseOrder')
            and   name  = 'UQ_PurchaseOrder_orderNo'
            and   indid > 0
            and   indid < 255)
   drop index PurchaseOrder.UQ_PurchaseOrder_orderNo
go

if exists (select 1
            from  sysobjects
           where  id = object_id('PurchaseOrder')
            and   type = 'U')
   drop table PurchaseOrder
go

/*==============================================================*/
/* Table: PurchaseOrder                                         */
/*==============================================================*/
create table PurchaseOrder (
   orderId              int                  identity,
   orderNo              nvarchar(30)         not null,
   summaryId            int                  null,
   sellerId             int                  not null,
   semester             nvarchar(20)         not null,
   totalCount           int                  not null default 0,
   totalAmount          decimal(10,2)        not null default 0,
   status               nvarchar(20)         not null default '待接单',
   orderTime            datetime             null,
   shipTime             datetime             null,
   acceptTime           datetime             null,
   diffDesc             nvarchar(200)        null,
   remark               nvarchar(200)        null,
   constraint PK_PURCHASEORDER primary key (orderId),
   constraint CK_PurchaseOrder_status_amount check (totalCount >= 0 AND totalAmount >= 0 AND status IN (N'待接单',N'已接单',N'已发货',N'待验收',N'差异处理中',N'已完成',N'已取消'))
)
go

if exists (select 1 from  sys.extended_properties
           where major_id = object_id('PurchaseOrder') and minor_id = 0)
begin 
   declare @CurrentUser sysname 
select @CurrentUser = user_name() 
execute sp_dropextendedproperty 'MS_Description',  
   'user', @CurrentUser, 'table', 'PurchaseOrder' 
 
end 


select @CurrentUser = user_name() 
execute sp_addextendedproperty 'MS_Description',  
   '采购订单（M3）', 
   'user', @CurrentUser, 'table', 'PurchaseOrder'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('PurchaseOrder')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'orderId')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'PurchaseOrder', 'column', 'orderId'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '自增主键',
   'user', @CurrentUser, 'table', 'PurchaseOrder', 'column', 'orderId'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('PurchaseOrder')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'orderNo')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'PurchaseOrder', 'column', 'orderNo'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   'CG+学期+流水',
   'user', @CurrentUser, 'table', 'PurchaseOrder', 'column', 'orderNo'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('PurchaseOrder')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'summaryId')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'PurchaseOrder', 'column', 'summaryId'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   'FK -> OrderSummary.summaryId，拆分来源',
   'user', @CurrentUser, 'table', 'PurchaseOrder', 'column', 'summaryId'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('PurchaseOrder')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'sellerId')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'PurchaseOrder', 'column', 'sellerId'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   'FK -> Seller.sellerId，承接书商',
   'user', @CurrentUser, 'table', 'PurchaseOrder', 'column', 'sellerId'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('PurchaseOrder')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'status')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'PurchaseOrder', 'column', 'status'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '待接单/已接单/已发货/待验收/差异处理中/已完成/已取消',
   'user', @CurrentUser, 'table', 'PurchaseOrder', 'column', 'status'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('PurchaseOrder')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'diffDesc')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'PurchaseOrder', 'column', 'diffDesc'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '缺书/验收差异追加，不改主状态',
   'user', @CurrentUser, 'table', 'PurchaseOrder', 'column', 'diffDesc'
go

/*==============================================================*/
/* Index: UQ_PurchaseOrder_orderNo                              */
/*==============================================================*/
create unique index UQ_PurchaseOrder_orderNo on PurchaseOrder (
orderNo ASC
)
go

alter table PurchaseOrder
   add constraint FK_PurchaseOrder_OrderSummary foreign key (summaryId)
      references OrderSummary (summaryId)
go

alter table PurchaseOrder
   add constraint FK_PurchaseOrder_Seller foreign key (sellerId)
      references Seller (sellerId)
go

if exists (select 1
   from sys.sysreferences r join sys.sysobjects o on (o.id = r.constid and o.type = 'F')
   where r.fkeyid = object_id('OrderDetail') and o.name = 'FK_OrderDetail_PurchaseOrder')
alter table OrderDetail
   drop constraint FK_OrderDetail_PurchaseOrder
go

if exists (select 1
   from sys.sysreferences r join sys.sysobjects o on (o.id = r.constid and o.type = 'F')
   where r.fkeyid = object_id('OrderDetail') and o.name = 'FK_OrderDetail_SummaryDetail')
alter table OrderDetail
   drop constraint FK_OrderDetail_SummaryDetail
go

if exists (select 1
            from  sysindexes
           where  id    = object_id('OrderDetail')
            and   name  = 'UQ_OrderDetail_order_textbook'
            and   indid > 0
            and   indid < 255)
   drop index OrderDetail.UQ_OrderDetail_order_textbook
go

if exists (select 1
            from  sysobjects
           where  id = object_id('OrderDetail')
            and   type = 'U')
   drop table OrderDetail
go

/*==============================================================*/
/* Table: OrderDetail                                           */
/*==============================================================*/
create table OrderDetail (
   detailId             int                  identity,
   orderId              int                  not null,
   summaryDetailId      int                  null,
   textbookId           int                  not null,
   isbn                 nvarchar(20)         not null,
   textbookName         nvarchar(100)        not null,
   unitPrice            decimal(10,2)        not null default 0,
   orderCount           int                  not null default 0,
   amount               decimal(10,2)        not null default 0,
   constraint PK_ORDERDETAIL primary key (detailId),
   constraint CK_OrderDetail_orderCount check (orderCount >= 0)
)
go

if exists (select 1 from  sys.extended_properties
           where major_id = object_id('OrderDetail') and minor_id = 0)
begin 
   declare @CurrentUser sysname 
select @CurrentUser = user_name() 
execute sp_dropextendedproperty 'MS_Description',  
   'user', @CurrentUser, 'table', 'OrderDetail' 
 
end 


select @CurrentUser = user_name() 
execute sp_addextendedproperty 'MS_Description',  
   '订单明细（M3）', 
   'user', @CurrentUser, 'table', 'OrderDetail'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('OrderDetail')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'detailId')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'OrderDetail', 'column', 'detailId'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '自增主键',
   'user', @CurrentUser, 'table', 'OrderDetail', 'column', 'detailId'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('OrderDetail')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'orderId')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'OrderDetail', 'column', 'orderId'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   'FK -> PurchaseOrder.orderId',
   'user', @CurrentUser, 'table', 'OrderDetail', 'column', 'orderId'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('OrderDetail')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'summaryDetailId')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'OrderDetail', 'column', 'summaryDetailId'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   'FK -> SummaryDetail.detailId，来源汇总明细',
   'user', @CurrentUser, 'table', 'OrderDetail', 'column', 'summaryDetailId'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('OrderDetail')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'textbookId')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'OrderDetail', 'column', 'textbookId'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '任务15补教材表FK',
   'user', @CurrentUser, 'table', 'OrderDetail', 'column', 'textbookId'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('OrderDetail')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'amount')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'OrderDetail', 'column', 'amount'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '= unitPrice * orderCount',
   'user', @CurrentUser, 'table', 'OrderDetail', 'column', 'amount'
go

/*==============================================================*/
/* Index: UQ_OrderDetail_order_textbook                         */
/*==============================================================*/
create unique index UQ_OrderDetail_order_textbook on OrderDetail (
orderId ASC,
textbookId ASC
)
go

alter table OrderDetail
   add constraint FK_OrderDetail_PurchaseOrder foreign key (orderId)
      references PurchaseOrder (orderId)
go

alter table OrderDetail
   add constraint FK_OrderDetail_SummaryDetail foreign key (summaryDetailId)
      references SummaryDetail (detailId)
go

if exists (select 1
   from sys.sysreferences r join sys.sysobjects o on (o.id = r.constid and o.type = 'F')
   where r.fkeyid = object_id('SellerEvaluation') and o.name = 'FK_SellerEvaluation_PurchaseOrder')
alter table SellerEvaluation
   drop constraint FK_SellerEvaluation_PurchaseOrder
go

if exists (select 1
   from sys.sysreferences r join sys.sysobjects o on (o.id = r.constid and o.type = 'F')
   where r.fkeyid = object_id('SellerEvaluation') and o.name = 'FK_SellerEvaluation_Seller')
alter table SellerEvaluation
   drop constraint FK_SellerEvaluation_Seller
go

if exists (select 1
            from  sysindexes
           where  id    = object_id('SellerEvaluation')
            and   name  = 'UQ_SellerEvaluation_order'
            and   indid > 0
            and   indid < 255)
   drop index SellerEvaluation.UQ_SellerEvaluation_order
go

if exists (select 1
            from  sysobjects
           where  id = object_id('SellerEvaluation')
            and   type = 'U')
   drop table SellerEvaluation
go

/*==============================================================*/
/* Table: SellerEvaluation                                      */
/*==============================================================*/
create table SellerEvaluation (
   evalId               int                  identity,
   orderId              int                  not null,
   sellerId             int                  not null,
   score                int                  not null,
   comment              nvarchar(500)        null,
   evaluator            nvarchar(50)         null,
   evalTime             datetime             not null default getdate(),
   constraint PK_SELLEREVALUATION primary key (evalId),
   constraint CK_SellerEvaluation_score check (score BETWEEN 1 AND 5)
)
go

if exists (select 1 from  sys.extended_properties
           where major_id = object_id('SellerEvaluation') and minor_id = 0)
begin 
   declare @CurrentUser sysname 
select @CurrentUser = user_name() 
execute sp_dropextendedproperty 'MS_Description',  
   'user', @CurrentUser, 'table', 'SellerEvaluation' 
 
end 


select @CurrentUser = user_name() 
execute sp_addextendedproperty 'MS_Description',  
   '书商评价（M3）', 
   'user', @CurrentUser, 'table', 'SellerEvaluation'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('SellerEvaluation')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'evalId')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'SellerEvaluation', 'column', 'evalId'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '自增主键',
   'user', @CurrentUser, 'table', 'SellerEvaluation', 'column', 'evalId'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('SellerEvaluation')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'orderId')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'SellerEvaluation', 'column', 'orderId'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   'FK -> PurchaseOrder.orderId，一单一评',
   'user', @CurrentUser, 'table', 'SellerEvaluation', 'column', 'orderId'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('SellerEvaluation')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'sellerId')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'SellerEvaluation', 'column', 'sellerId'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   'FK -> Seller.sellerId',
   'user', @CurrentUser, 'table', 'SellerEvaluation', 'column', 'sellerId'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('SellerEvaluation')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'score')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'SellerEvaluation', 'column', 'score'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '1~5 星',
   'user', @CurrentUser, 'table', 'SellerEvaluation', 'column', 'score'
go

if exists(select 1 from sys.extended_properties p where
      p.major_id = object_id('SellerEvaluation')
  and p.minor_id = (select c.column_id from sys.columns c where c.object_id = p.major_id and c.name = 'evaluator')
)
begin
   declare @CurrentUser sysname
select @CurrentUser = user_name()
execute sp_dropextendedproperty 'MS_Description', 
   'user', @CurrentUser, 'table', 'SellerEvaluation', 'column', 'evaluator'

end


select @CurrentUser = user_name()
execute sp_addextendedproperty 'MS_Description', 
   '教材管理员姓名/账号',
   'user', @CurrentUser, 'table', 'SellerEvaluation', 'column', 'evaluator'
go

/*==============================================================*/
/* Index: UQ_SellerEvaluation_order                             */
/*==============================================================*/
create unique index UQ_SellerEvaluation_order on SellerEvaluation (
orderId ASC
)
go

alter table SellerEvaluation
   add constraint FK_SellerEvaluation_PurchaseOrder foreign key (orderId)
      references PurchaseOrder (orderId)
go

alter table SellerEvaluation
   add constraint FK_SellerEvaluation_Seller foreign key (sellerId)
      references Seller (sellerId)
go
