import BaseMailerABI from './abi/BaseMailer.json';
import EmailWalletABI from './abi/EmailWallet.json';

export { BaseMailerABI, EmailWalletABI };

export const CONTRACTS = {
  BaseMailer: BaseMailerABI,
  EmailWallet: EmailWalletABI,
} as const;

export type ContractName = keyof typeof CONTRACTS;
