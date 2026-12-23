export type RoomVisibility="public"|"private";
export type RoomStatus="waiting"|"countdown"|"in_progress"|"finished"|"cancelled";
export type PlayerStatus="alive"|"eliminated"|"disconnected";
export interface PartyPlayer{id:string;displayName:string;lives:number;rarityMeter:number;status:PlayerStatus;joinedAt:number}
export interface PartyRoom{id:string;code:string;hostId:string;visibility:RoomVisibility;status:RoomStatus;maxPlayers:4|6|8|10;players:PartyPlayer[];currentPlayerId:string|null;roundNumber:number;categoryId:string|null;fuseDeadlineAt:number|null;usedAnswerKeys:string[];version:number}
