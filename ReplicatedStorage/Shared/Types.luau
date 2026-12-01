--!strict

export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Mythic" | "Legendary" | "Secret"
export type WeightClass = "Light" | "Medium" | "Heavy"
export type MaterialId =
    "DungeonIron"
    | "ArcaneCrystal"
    | "ArcaneCore"
    | "MythicCore"
    | "LegendaryMaterial"
export type PedestalState = "Opening" | "Displayed"

export type SalvageRewardDefinition = {
    MaterialId: MaterialId,
    MinAmount: number,
    MaxAmount: number,
    Chance: number,
}
export type TreasureVisualConfig = {
    Color: Color3,
    Scale: number,
    GlowBrightness: number,
    GlowRange: number,
    ParticleRate: number,
    SoundId: string?,
}
export type MaterialDefinition = { Id: MaterialId, DisplayName: string }
export type RarityDefinition = {
    Id: Rarity,
    DisplayName: string,
    Chance: number,
    IncomeMin: number,
    IncomeMax: number,
    OpeningSeconds: number,
    WeightClass: WeightClass,
    VisualConfig: TreasureVisualConfig,
    SalvageRewards: { SalvageRewardDefinition },
}
export type TreasureDefinition = {
    Id: string,
    DisplayName: string,
    Rarity: Rarity,
    BaseIncomePerSecond: number,
    SalvageRewards: { SalvageRewardDefinition },
    ModelId: string,
    CarryOffset: CFrame,
    WeightClass: WeightClass,
    VisualConfig: TreasureVisualConfig,
}

export type EnemyAnimationSet = {
    FolderName: string,
    Idle: string,
    Walk: string,
    Attack: string,
    Death: string,
    AttackHitTime: number,
    DeathDuration: number,
}
export type EnemyDefinition = {
    Id: string,
    DisplayName: string,
    TemplateName: string,
    LootTableId: string,
    Rarity: Rarity,
    DifficultyTier: number,
    SpawnWeight: number,
    MaxHealth: number,
    Damage: number,
    AttackCooldown: number,
    AggroRange: number,
    AttackRange: number,
    WalkSpeed: number,
    RespawnSeconds: number,
    LeashRadius: number,
    Animations: EnemyAnimationSet,
}
export type LootTableDefinition = {
    Id: string,
    Tier: number,
    RarityWeights: { [Rarity]: number },
    RewardsByRarity: { [Rarity]: { string } },
}
export type CargoKind = "Chest" | "Treasure"
export type CargoSecurity = "Vulnerable" | "Secured"
export type SecuredCargoRecord = {
    InstanceId: string,
    Kind: CargoKind,
    RewardId: string,
    Tier: number,
    Rarity: Rarity,
    IncomePerSecond: number,
    AcquiredAt: number,
}
export type EncounterRoomDefinition = { Id: string, TemplateName: string, Weight: number }
export type EncounterContext = {
    AguardarOcupante: boolean?,
    Ocupante: Player?,
    EncounterId: string,
    SocketId: string,
    Room: Model,
    EnemyAnchor: BasePart,
    LootAnchor: BasePart,
    RoomBounds: BasePart,
    ReturnPoint: BasePart,
}
export type WeaponEffectDefinition = {
    AccentColor: Color3,
    MaterialOverride: Enum.Material?,
    HighlightFillTransparency: number,
    HighlightOutlineTransparency: number,
    TrailEnabled: boolean,
    TrailLifetime: number,
    ParticleRate: number,
    LightBrightness: number,
    LightRange: number,
}
export type WeaponComboHitDefinition = {
    Damage: number,
    Duration: number,
    HitTime: number,
    Knockback: number,
}
export type WeaponComboDefinition = {
    ResetSeconds: number,
    Hits: { WeaponComboHitDefinition },
}
export type WeaponDefinition = {
    Id: string,
    Level: number,
    DisplayName: string,
    TemplateName: string,
    ToolTip: string,
    Damage: number,
    Cooldown: number,
    Range: number,
    Combo: WeaponComboDefinition?,
    VisualOffset: CFrame,
    FlipGripLongAxis: boolean,
    GripAtOppositeLongAxisEnd: boolean,
    GripInset: number,
    Effects: WeaponEffectDefinition,
}
export type UpgradeDefinition = {
    Id: string,
    Cost: number,
    MaxLevel: number,
    UnlockWeaponLevel: number,
}
export type TreasureRecord = {
    InstanceId: string,
    DefinitionId: string,
    IncomePerSecond: number,
    State: PedestalState,
    OpenCompleteAt: number,
}
export type SessionRecord = { JobId: string, LeaseUntil: number }
export type PlayerProfileV4 = {
    SchemaVersion: number,
    Cash: number,
    PedestalCapacity: number,
    Pedestals: { [string]: TreasureRecord },
    Upgrades: { Workshop: number },
    Equipment: { WeaponLevel: number, EspadasDesbloqueadas: { [string]: boolean }? },
    Stats: { Luck: number },
    Materials: { [MaterialId]: number },
    SecuredCargo: { SecuredCargoRecord },
    LastAccruedAt: number,
    OfflineRateSnapshot: number,
    Session: SessionRecord,
}
export type PlayerProfileV3 = PlayerProfileV4
export type PlayerProfileV2 = PlayerProfileV4
export type PlayerProfileV1 = PlayerProfileV4

-- Remote Remotes.RequestAbility (servidor -> todos): FireAllClients("MovimentoElemental", modelo, plano).
-- Pontos são posições da raiz amostradas a TaxaAmostras Hz a partir de Instante (GetServerTimeNow);
-- Pontos[1] é a origem. Olhar é a direção horizontal final (nil mantém a atual).
-- O cliente dono da posse de rede executa; os demais só recebem para efeitos.
export type TipoMovimentoElemental = "Avanco" | "Recuo" | "Dash" | "Parar"
export type PlanoMovimentoElemental = {
    Identificador: number,
    Tipo: TipoMovimentoElemental,
    Instante: number,
    Duracao: number,
    Pontos: { Vector3 },
    Olhar: Vector3?,
}

return {}
