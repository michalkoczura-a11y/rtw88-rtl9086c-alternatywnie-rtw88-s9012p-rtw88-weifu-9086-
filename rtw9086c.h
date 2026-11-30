/* SPDX-License-Identifier: GPL-2.0 OR BSD-3-Clause */
/* Copyright(c) 2018-2019  Realtek Corporation
 */

#ifndef __RTW9086C_H__
#define __RTW9086C_H__

#include "rtw8723x.h"

extern const struct rtw_chip_info rtw9086c_hw_spec;

/* RTL9086C phy_status layout (byte offsets into the raw phy_status buffer).
 *
 * The 9086C does not use the page0/page1 scheme of the PCIe/USB parts: the
 * first byte is the path-A AGC word (gain:7, trsw:1), not a page selector.
 * The layout below mirrors the vendor recv_phy_status_st structure:
 *
 *   off  field
 *   0    path_agc[0]  (gain:7, trsw:1)
 *   1    path_agc[1]  (gain:7, trsw:1)
 *   2    ch_corr[0]
 *   3    ch_corr[1]
 *   4    cck_sig_qual_ofdm_pwdb_all
 *   5    cck_agc_rpt_ofdm_cfosho_a
 *   6    cck_rpt_b_ofdm_cfosho_b
 *   7    rsvd_1
 *   8    noise_power_db_msb
 *   9    path_cfotail[0]
 *   10   path_cfotail[1]
 *   11   pcts_mask[0]
 *   12   pcts_mask[1]
 *   13   stream_rxevm[0]
 *   14   stream_rxevm[1]
 *   15   path_rxsnr[0]
 *   16   path_rxsnr[1]
 *   17   noise_power_db_lsb
 *   18-20 rsvd_2[3]
 *   21   stream_csi[0]
 *   22   stream_csi[1]
 *   23   stream_target_csi[0]
 *   24   stream_target_csi[1]
 *   25   sig_evm
 *   26   rsvd_3
 *   27   bitfield (antsel_rx_keep_2:1, sgi_en:1, rxsc:2, idle_long:1,
 *               r_ant_train_en:1, ant_sel_b:1, ant_sel:1)
 */
#define GET_PHY_STAT_AGC_A(phy_stat)		((phy_stat)[0] & 0x7f)
#define GET_PHY_STAT_AGC_B(phy_stat)		((phy_stat)[1] & 0x7f)
#define GET_PHY_STAT_OFDM_PWDB(phy_stat)	((phy_stat)[4])
#define GET_PHY_STAT_CCK_AGC_RPT(phy_stat)	((phy_stat)[5])
#define GET_PHY_STAT_RXSC(phy_stat)		(((phy_stat)[27] >> 2) & 0x3)
#define GET_PHY_STAT_RXEVM_A(phy_stat)		((s8)(phy_stat)[13])
#define GET_PHY_STAT_CFO_TAIL_A(phy_stat)	((s8)(phy_stat)[9])
#define GET_PHY_STAT_RXSNR_A(phy_stat)		((phy_stat)[15])

#define RTW_DEF_OFDM_SWING_INDEX	28
#define RTW_DEF_CCK_SWING_INDEX		28

#define CCK_DFIR_NR		3

#endif
