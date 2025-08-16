# ChainTrove

## Overview

ChainTrove is a decentralized NFT marketplace built on the Stacks blockchain using the Clarity smart contract language. It enables creators to mint NFTs, list them for sale, and allows buyers to purchase tokens securely using STX. ChainTrove follows the SIP-009 NFT standard, ensuring compatibility across the Stacks ecosystem.

## Features

* **NFT Minting**: Creators can mint new NFTs with associated metadata URIs.
* **Secure Transfers**: Tokens can be safely transferred between owners following SIP-009 rules.
* **Listings and Sales**: NFT owners can list their tokens for sale at a specified price and remove listings at any time.
* **Purchasing**: Buyers can purchase listed NFTs directly with STX, and ownership is transferred upon successful payment.
* **Compliance**: Implements the SIP-009 NFT trait for maximum interoperability.

## Contract Components

* **Constants**: Defines contract owner, error codes, and reusable values.
* **NFT Asset**: `nft-marketplace` defined as the core NFT asset.
* **Data Variables**: Maintains the last minted token ID.
* **Maps**:

  * `tokens` stores token metadata (URI).
  * `listings` stores sales information including price and seller.
* **Public Functions**:

  * `mint`: Mint a new NFT with metadata.
  * `transfer`: Transfer ownership of a token.
  * `list-for-sale`: List a token with a sale price.
  * `remove-listing`: Remove a token from sale.
  * `buy-token`: Purchase a listed token.
* **Read-Only Functions**:

  * `get-owner`: Retrieve the owner of a token.
  * `get-last-token-id`: Get the most recently minted token ID.
  * `get-token-uri`: Fetch metadata for a token.
  * `get-listing`: Retrieve listing details for a token.

## Error Codes

* `u100`: Unauthorized action (owner only).
* `u101`: Caller is not the token owner.
* `u102`: Token not found.
* `u103`: Token not listed for sale.
* `u104`: Insufficient funds to complete purchase.